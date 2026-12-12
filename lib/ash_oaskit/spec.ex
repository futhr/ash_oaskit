defmodule AshOaskit.Spec do
  @moduledoc """
  Runtime support and behaviour for spec modules defined with `use AshOaskit`.

  Define a module once and call `MyAppWeb.ApiSpec.spec/0` wherever you
  need its OpenAPI document.

      defmodule MyAppWeb.ApiSpec do
        use AshOaskit,
          domains: [MyApp.Blog],
          title: "My API",
          api_version: "1.0.0"
      end

  Pass the module to `AshOaskit.Router` to serve the document or run
  `mix openapi.dump MyAppWeb.ApiSpec` to export it. The module implements
  `Oaskit`, so you can also use it with `Oaskit.Plugs.SpecProvider` and
  `Oaskit.Plugs.ValidateRequest` for documented Phoenix controllers.

  ## Options

  | Option | Type | Default | Description |
  |--------|------|---------|-------------|
  | `:domains` | `[module()]` | **required** | Ash domains to include |
  | `:version` | `"3.0"` or `"3.1"` | `"3.1"` | OpenAPI version |
  | `:title` | `String.t()` | `"API"` | `info.title` |
  | `:api_version` | `String.t()` | `"1.0.0"` | `info.version` |
  | `:description` | `String.t()` | `nil` | `info.description` |
  | `:terms_of_service` | `String.t()` | `nil` | `info.termsOfService` |
  | `:contact` | `map()` | `nil` | `info.contact` |
  | `:license` | `map()` | `nil` | `info.license` |
  | `:servers` | `[String.t() \\| map()]` | `[%{"url" => "/"}]` | `servers` array |
  | `:security` | `[map()]` | `nil` | Top-level security requirements |
  | `:external_docs` | `map()` | `nil` | External documentation object |
  | `:router` | `module()` | `nil` | Phoenix router for controller introspection |
  | `:modify_open_api` | function or MFA | `nil` | Post-generation hook (see `AshOaskit.SpecModifier`) |
  | `:spec_builder` | `module()` | `nil` | `AshOaskit.SpecBuilder` implementation |
  | `:cache` | `boolean()` | `true` | Cache the generated spec |
  | `:resource_scope` | `:all` or `:routed` | `:all` | Which resources seed schemas and tags — `:routed` limits them to resources contributing at least one route (plus their transitive relationship/embedded closure) |
  | `:group_by` | `:resource`, `:domain`, or `:custom` | domain configuration | Operation tag grouping |

  ## Customizing the spec

  Override `c:modify_spec/1` to customize the document before caching.
  The built-in generator passes a normalized map with string keys.
  Custom builders may return native keys. AshOaskit normalizes their
  results and any edits made by the callback before caching.

      defmodule MyAppWeb.ApiSpec do
        use AshOaskit, domains: [MyApp.Blog]

        @impl AshOaskit.Spec
        def modify_spec(spec) do
          put_in(spec, ["components", "securitySchemes"], %{
            "bearerAuth" => %{"type" => "http", "scheme" => "bearer"}
          })
        end
      end

  ## Caching

  By default Oaskit stores the document in `:persistent_term` under
  `{:ash_oaskit_cache, module, cache_variant}`. Override `cache_variant/0`
  for a bounded set of variants or `cache/1` to use another backend.

  With the Oaskit application running, concurrent requests for the same
  key normally share one build. A caller can generate its own document
  if the wait times out. Keep callbacks safe to repeat.

  Set `cache: false` on one module or use `config :ash_oaskit, cache_specs: false`
  in `config/dev.exs` to bypass caching across the application. This lets
  reloaded code take effect without restarting the VM.

  ## Dual-version output

  The cache key does not include `:version`. To serve OpenAPI 3.0 and 3.1
  side by side, define two spec modules with different `:version` options.
  """

  @typedoc "Compile-time options accepted by `use AshOaskit`."
  @type option ::
          {:domains, [module()]}
          | {:version, String.t()}
          | {:title, String.t()}
          | {:api_version, String.t()}
          | {:description, String.t()}
          | {:terms_of_service, String.t()}
          | {:contact, map()}
          | {:license, map()}
          | {:servers, [String.t() | map()]}
          | {:security, [map()]}
          | {:external_docs, map()}
          | {:router, module()}
          | {:modify_open_api, function() | {module(), atom(), [term()]} | [term()]}
          | {:resource_scope, :all | :routed}
          | {:group_by, :resource | :domain | :custom}
          | {:spec_builder, module()}
          | {:cache, boolean()}

  @doc """
  Invoked after the spec is generated, before it is cached.

  Override to add security schemes, vendor extensions, or any other
  post-processing. Receives and must return the spec map.
  """
  @callback modify_spec(spec :: map()) :: map()

  @known_options ~w(domains version title api_version description terms_of_service
                    contact license servers security external_docs router
                    modify_open_api spec_builder cache resource_scope group_by)a

  @valid_versions ~w(3.0 3.1)

  @valid_resource_scopes [:all, :routed]

  @doc """
  Validates `use AshOaskit` options at compile time.

  Raises `ArgumentError` for unknown options, a missing or empty
  `:domains` list, or an unsupported `:version`.

  ## Examples

      iex> AshOaskit.Spec.validate_opts!([domains: [MyApp.Blog]], MyModule)
      [domains: [MyApp.Blog]]
  """
  @spec validate_opts!([option()], module()) :: [option()]
  def validate_opts!(opts, module) do
    unless Keyword.keyword?(opts) do
      raise ArgumentError,
            "use AshOaskit expects a keyword list of options, got: #{inspect(opts)}"
    end

    case Keyword.keys(opts) -- @known_options do
      [] ->
        :ok

      unknown ->
        raise ArgumentError, """
        use AshOaskit in #{inspect(module)} got unknown option(s): \
        #{inspect(unknown)}. Known options: #{inspect(@known_options)}\
        """
    end

    validate_domains!(Keyword.get(opts, :domains), module)
    validate_version!(Keyword.get(opts, :version, "3.1"), module)
    validate_resource_scope!(Keyword.get(opts, :resource_scope, :all), module)
    validate_grouping!(Keyword.get(opts, :group_by, :resource), module)

    opts
  end

  @doc """
  Builds (and caches) the OpenAPI spec for a spec module.

  Used by the `spec/0` callback that `use AshOaskit` defines. The cache
  is keyed on the module and its `cache_variant/0`, and can be disabled
  per module (`cache: false`) or globally
  (`config :ash_oaskit, cache_specs: false`).

  ## Parameters

    - `module` - The spec module (`use AshOaskit`)
    - `opts` - The validated `use AshOaskit` options

  ## Returns

  The OpenAPI specification map.
  """
  @spec build(module(), [option()]) :: map()
  def build(module, opts) do
    if cache?(opts) do
      cache_key = {:ash_oaskit_cache, module, module.cache_variant()}
      Oaskit.cached(module, cache_key, fn -> generate(module, opts) end)
    else
      generate(module, opts)
    end
  end

  defp generate(module, opts) do
    builder = Keyword.get(opts, :spec_builder)
    spec = validate_result!(generate_spec(builder, opts), "spec builder for #{inspect(module)}")
    modified = validate_result!(module.modify_spec(spec), "#{inspect(module)}.modify_spec/1")

    # OpenApi.spec/1 already normalized and validated the built-in result.
    # A custom builder can return native keys even when modify_spec/1 is a no-op.
    if is_nil(builder) and modified === spec do
      spec
    else
      AshOaskit.OpenApi.normalize_spec!(modified)
    end
  end

  defp validate_result!(result, _) when is_map(result), do: result

  defp validate_result!(result, callback),
    do: raise(ArgumentError, "#{callback} must return a spec map, got: #{inspect(result)}")

  defp generate_spec(nil, opts) do
    opts
    |> Keyword.take(@known_options -- [:spec_builder, :cache])
    |> AshOaskit.OpenApi.spec()
  end

  defp generate_spec(builder, opts) do
    # SpecBuilder takes the OpenAPI version separately and the API version in opts.
    builder_opts =
      opts
      |> Keyword.drop([:spec_builder, :cache, :version, :api_version])
      |> Keyword.put(:version, Keyword.get(opts, :api_version, "1.0.0"))
      |> Map.new()

    builder.spec(Keyword.get(opts, :version, "3.1"), builder_opts)
  end

  defp cache?(opts) do
    Keyword.get(opts, :cache, true) and
      Application.get_env(:ash_oaskit, :cache_specs, true)
  end

  defp validate_domains!(domains, module) do
    unless is_list(domains) and domains != [] and Enum.all?(domains, &is_atom/1) do
      raise ArgumentError, """
      use AshOaskit in #{inspect(module)} requires a non-empty :domains \
      list of Ash domain modules, got: #{inspect(domains)}\
      """
    end
  end

  defp validate_version!(version, module) do
    unless version in @valid_versions do
      raise ArgumentError, """
      use AshOaskit in #{inspect(module)} got an unsupported :version \
      #{inspect(version)}. Supported versions: #{inspect(@valid_versions)}\
      """
    end
  end

  defp validate_resource_scope!(scope, module) do
    unless scope in @valid_resource_scopes do
      raise ArgumentError, """
      use AshOaskit in #{inspect(module)} got an unsupported \
      :resource_scope #{inspect(scope)}. Supported scopes: \
      #{inspect(@valid_resource_scopes)}\
      """
    end
  end

  defp validate_grouping!(grouping, module) do
    unless grouping in [:resource, :domain, :custom] do
      raise ArgumentError,
            "use AshOaskit in #{inspect(module)} got an unsupported :group_by #{inspect(grouping)}"
    end
  end
end
