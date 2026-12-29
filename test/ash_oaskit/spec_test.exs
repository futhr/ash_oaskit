defmodule AshOaskit.SpecTest do
  @moduledoc false

  use ExUnit.Case, async: false

  doctest AshOaskit.Spec

  defmodule BoundarySpec do
    use AshOaskit, domains: [AshOaskit.Test.SimpleDomain]
    @impl AshOaskit.Spec
    def modify_spec(spec), do: Process.get(:boundary_modifier, &Function.identity/1).(spec)

    @impl Oaskit
    def cache_variant, do: Process.get(:boundary_variant)
  end

  defmodule InvalidBuilder do
    @spec spec(term(), term()) :: :invalid
    def spec(_, _), do: :invalid
  end

  test "invalid callback results and missing references never populate the cache" do
    for modifier <- [
          fn _ -> :invalid end,
          fn s ->
            put_in(s, ["components", "schemas", "Bad"], %{
              "$ref" => "#/components/schemas/Missing"
            })
          end,
          fn s -> Map.put(s, "x-data", %{:name => 1, "name" => 1.0}) end,
          fn s -> Map.put(s, "tags", [%{name: "Post"}, %{"name" => "Post"}]) end,
          fn s -> Map.put(s, "x-data", <<255>>) end
        ] do
      variant = make_ref()
      Process.put(:boundary_variant, variant)
      Process.put(:boundary_modifier, modifier)
      key = {:ash_oaskit_cache, BoundarySpec, variant}
      assert_raise ArgumentError, fn -> BoundarySpec.spec() end
      assert BoundarySpec.cache({:get, key}) == :error

      Process.delete(:boundary_modifier)
      valid = BoundarySpec.spec()
      assert {:ok, ^valid} = BoundarySpec.cache({:get, key})
      :persistent_term.erase(key)
    end
  end

  test "callback programming errors propagate and custom builder return errors have context" do
    Process.put(:boundary_modifier, fn _ -> raise ArithmeticError end)
    Process.put(:boundary_variant, make_ref())
    assert_raise ArithmeticError, fn -> BoundarySpec.spec() end

    assert_raise ArgumentError, ~r/spec builder.*BoundarySpec.*must return a spec map/, fn ->
      AshOaskit.Spec.build(BoundarySpec,
        domains: [AshOaskit.Test.SimpleDomain],
        spec_builder: InvalidBuilder,
        cache: false
      )
    end
  end

  test "customization is normalized before caching and retains native JSON values" do
    variant = make_ref()
    Process.put(:boundary_variant, variant)
    Process.put(:boundary_modifier, &Map.put(&1, :"x-data", [nil, true, false, 1, 1.0]))
    on_exit(fn -> :persistent_term.erase({:ash_oaskit_cache, BoundarySpec, variant}) end)
    assert BoundarySpec.spec()["x-data"] === [nil, true, false, 1, 1.0]
  end

  defmodule BlogSpec do
    @moduledoc false
    use AshOaskit,
      domains: [AshOaskit.Test.Blog],
      title: "Blog API",
      api_version: "2.0.0"
  end

  defmodule Blog30Spec do
    @moduledoc false
    use AshOaskit,
      domains: [AshOaskit.Test.Blog],
      version: "3.0"
  end

  defmodule UncachedSpec do
    @moduledoc false
    use AshOaskit,
      domains: [AshOaskit.Test.Blog],
      cache: false
  end

  defmodule ModifiedSpec do
    @moduledoc false
    use AshOaskit, domains: [AshOaskit.Test.Blog]

    @impl AshOaskit.Spec
    def modify_spec(spec) do
      put_in(spec, ["components", "securitySchemes"], %{
        "bearerAuth" => %{"type" => "http", "scheme" => "bearer"}
      })
    end
  end

  defmodule RawBuilder do
    @moduledoc false
    @behaviour AshOaskit.SpecBuilder

    @impl true
    def spec(version, opts) do
      %{
        openapi: if(version == "3.0", do: "3.0.3", else: "3.1.0"),
        info: %{title: "Custom", version: opts.version},
        paths: %{}
      }
    end
  end

  defmodule BuilderSpec do
    @moduledoc false
    use AshOaskit,
      domains: [AshOaskit.Test.Blog],
      title: "Builder API",
      api_version: "9.9.9",
      spec_builder: AshOaskit.SpecBuilder.Default,
      cache: false
  end

  setup do
    for module <- [BlogSpec, Blog30Spec, ModifiedSpec, UncachedSpec] do
      :persistent_term.erase({:ash_oaskit_cache, module, nil})
    end

    :ok
  end

  describe "spec/0" do
    test "generates a normalized spec from the configured domains" do
      spec = BlogSpec.spec()

      assert spec["openapi"] == "3.1.0"
      assert spec["info"]["title"] == "Blog API"
      assert spec["info"]["version"] == "2.0.0"
      assert Map.has_key?(spec["paths"], "/posts")
    end

    test "honors the :version option" do
      assert Blog30Spec.spec()["openapi"] == "3.0.3"
    end

    test "routes through a custom spec builder" do
      spec = BuilderSpec.spec()

      assert spec["info"]["title"] == "Builder API"
      assert spec["info"]["version"] == "9.9.9"
    end

    test "exposes the use options for introspection" do
      assert BlogSpec.__ash_oaskit__()[:title] == "Blog API"
    end
  end

  describe "option validation" do
    test "grouping determines document tags and operation tags in both versions" do
      for {version, expected} <- [{"3.0", "3.0.3"}, {"3.1", "3.1.0"}],
          {grouping, names, tag} <- [
            {:resource, ["Post", "Comment"], "Post"},
            {:domain, ["Blog"], "Blog"},
            {:custom, ["Blog"], "Blog"}
          ] do
        opts = [
          domains: [AshOaskit.Test.Blog],
          version: version,
          group_by: grouping,
          cache: false
        ]

        assert AshOaskit.Spec.validate_opts!(opts, BlogSpec) == opts

        spec = AshOaskit.Spec.build(BlogSpec, opts)
        assert spec["openapi"] == expected
        assert Enum.map(spec["tags"], & &1["name"]) == names
        assert spec["paths"]["/posts"]["get"]["tags"] == [tag]
      end
    end

    test "rejects unsupported grouping" do
      assert_raise ArgumentError, ~r/unsupported :group_by/, fn ->
        AshOaskit.Spec.validate_opts!(
          [domains: [AshOaskit.Test.Blog], group_by: :invalid],
          BlogSpec
        )
      end
    end

    test "raises on unknown options" do
      assert_raise ArgumentError, ~r/unknown option/, fn ->
        defmodule BadOption do
          use AshOaskit, domains: [AshOaskit.Test.Blog], titel: "typo"
        end
      end
    end

    test "raises on missing domains" do
      assert_raise ArgumentError, ~r/non-empty :domains/, fn ->
        defmodule NoDomains do
          use AshOaskit, title: "API"
        end
      end
    end

    test "raises on empty domains" do
      assert_raise ArgumentError, ~r/non-empty :domains/, fn ->
        defmodule EmptyDomains do
          use AshOaskit, domains: []
        end
      end
    end

    test "raises on unsupported versions" do
      assert_raise ArgumentError, ~r/unsupported :version/, fn ->
        defmodule BadVersion do
          use AshOaskit, domains: [AshOaskit.Test.Blog], version: "2.0"
        end
      end
    end
  end

  describe "caching" do
    test "concurrent first requests share one customized build for each OpenAPI version" do
      for {version, openapi} <- [{"3.0", "3.0.3"}, {"3.1", "3.1.0"}] do
        variant = make_ref()
        key = {:ash_oaskit_cache, BoundarySpec, variant}
        on_exit(fn -> :persistent_term.erase(key) end)

        first = start_cached_build(self(), variant, version)
        assert_receive {:requesting, first_pid}, 1000
        assert first_pid == first.pid
        assert_receive {:building, builder}, 1000
        assert builder == first.pid

        second = start_cached_build(self(), variant, version)
        assert_receive {:requesting, second_pid}, 1000
        assert second_pid == second.pid
        refute_receive {:building, _}, 100

        send(builder, :finish_build)
        spec = Task.await(first)
        assert Task.await(second) == spec
        assert spec["openapi"] == openapi
        assert {:ok, ^spec} = BoundarySpec.cache({:get, key})
      end
    end

    test "caches the generated spec in persistent_term" do
      key = {:ash_oaskit_cache, BlogSpec, nil}
      assert :persistent_term.get(key, :missing) == :missing

      spec = BlogSpec.spec()

      assert :persistent_term.get(key, :missing) == spec
      assert BlogSpec.spec() == spec
    end

    test "cache: false bypasses the cache" do
      key = {:ash_oaskit_cache, UncachedSpec, nil}
      UncachedSpec.spec()

      assert :persistent_term.get(key, :missing) == :missing
    end

    test "config :ash_oaskit, cache_specs: false bypasses the cache globally" do
      previous = Application.fetch_env(:ash_oaskit, :cache_specs)

      on_exit(fn ->
        case previous do
          {:ok, value} -> Application.put_env(:ash_oaskit, :cache_specs, value)
          :error -> Application.delete_env(:ash_oaskit, :cache_specs)
        end
      end)

      Application.put_env(:ash_oaskit, :cache_specs, false)

      key = {:ash_oaskit_cache, BlogSpec, nil}
      BlogSpec.spec()

      assert :persistent_term.get(key, :missing) == :missing
    end

    test "cache_variant/0 isolates customized documents and reuses a previous variant" do
      first = make_ref()
      second = make_ref()

      for {variant, label} <- [{first, "one"}, {second, "two"}] do
        key = {:ash_oaskit_cache, BoundarySpec, variant}
        on_exit(fn -> :persistent_term.erase(key) end)
        Process.put(:boundary_variant, variant)
        Process.put(:boundary_modifier, &Map.put(&1, "x-tenant", label))

        spec = BoundarySpec.spec()
        assert spec["x-tenant"] == label
        assert {:ok, ^spec} = BoundarySpec.cache({:get, key})
      end

      Process.put(:boundary_variant, first)
      Process.put(:boundary_modifier, fn _ -> flunk("rebuilt a cached variant") end)
      assert BoundarySpec.spec()["x-tenant"] == "one"
    end
  end

  describe "modify_spec/1" do
    test "an unchanged custom builder result still needs normalization" do
      for {version, expected} <- [{"3.0", "3.0.3"}, {"3.1", "3.1.0"}] do
        spec =
          AshOaskit.Spec.build(BoundarySpec,
            domains: [AshOaskit.Test.SimpleDomain],
            version: version,
            api_version: "2.0.0",
            spec_builder: RawBuilder,
            cache: false
          )

        assert spec === %{
                 "openapi" => expected,
                 "info" => %{"title" => "Custom", "version" => "2.0.0"},
                 "paths" => %{},
                 "components" => %{"schemas" => %{}}
               }
      end
    end

    test "a callback can change the numeric type of an extension" do
      Process.put(:boundary_modifier, fn %{"x-count" => 1} = spec ->
        Map.put(spec, "x-count", 1.0)
      end)

      for version <- ["3.0", "3.1"] do
        spec =
          AshOaskit.Spec.build(BoundarySpec,
            domains: [AshOaskit.Test.SimpleDomain],
            version: version,
            modify_open_api: &Map.put(&1, "x-count", 1),
            cache: false
          )

        assert spec["x-count"] === 1.0
      end
    end

    test "is applied to the generated spec and cached" do
      spec = ModifiedSpec.spec()

      assert spec["components"]["securitySchemes"]["bearerAuth"]["scheme"] == "bearer"

      cached = :persistent_term.get({:ash_oaskit_cache, ModifiedSpec, nil}, :missing)
      assert cached["components"]["securitySchemes"]["bearerAuth"]
    end
  end

  describe "oaskit integration" do
    test "Oaskit builds item and collection operations for both versions" do
      for module <- [BlogSpec, Blog30Spec] do
        assert {operations, _} = Oaskit.build_spec!(module)
        assert Map.has_key?(operations, "get_post_read")
        assert Map.has_key?(operations, "get_post_read_list")
      end
    end

    test "Oaskit.to_json!/1 renders the complete document" do
      for module <- [BlogSpec, Blog30Spec] do
        assert Jason.decode!(Oaskit.to_json!(module)) === module.spec()
      end
    end
  end

  defp start_cached_build(parent, variant, version) do
    Task.async(fn ->
      Process.put(:boundary_variant, variant)
      Process.put(:boundary_modifier, &wait_for_build_release(&1, parent))
      send(parent, {:requesting, self()})

      AshOaskit.Spec.build(BoundarySpec,
        domains: [AshOaskit.Test.SimpleDomain],
        version: version
      )
    end)
  end

  defp wait_for_build_release(spec, parent) do
    send(parent, {:building, self()})

    receive do
      :finish_build -> spec
    after
      5000 -> raise "cached build was not released"
    end
  end
end
