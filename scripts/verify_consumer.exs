# Run with `mix run scripts/verify_consumer.exs [minimal|minimum|integrations|locked]`.
# Every fixture uses a built Hex archive. Only locked mode copies the checkout lock.
mode = List.first(System.argv()) || "minimal"

unless mode in ["minimal", "minimum", "integrations", "locked"],
  do: Mix.raise("Unknown consumer mode")

{temp, 0} = System.cmd("mktemp", ["-d"])
temp = String.trim(temp)
archive = Path.join(temp, "ash_oaskit.tar")
package = Path.join(temp, "package")
consumer = Path.join(temp, "consumer")

run = fn args, cwd ->
  case System.cmd("mix", args,
         cd: cwd,
         env: [
           {"MIX_ENV", "prod"},
           {"MIX_BUILD_PATH", nil},
           {"MIX_BUILD_ROOT", nil},
           {"MIX_DEPS_PATH", nil},
           {"MIX_LOCKFILE", nil}
         ],
         into: IO.stream()
       ) do
    {_, 0} -> :ok
    {_, status} -> Mix.raise("Consumer command failed (#{status}): mix #{Enum.join(args, " ")}")
  end
end

# Advisories in third-party packages are reported without failing the consumer check.
audit = fn cwd ->
  case System.cmd("mix", ["hex.audit"], cd: cwd, env: [{"MIX_ENV", "prod"}], into: IO.stream()) do
    {_, 0} -> :ok
    {_, _} -> IO.puts("::warning title=Dependency advisories::mix hex.audit reported advisories")
  end
end

try do
  run.(["hex.build", "--output", archive], File.cwd!())
  File.mkdir_p!(package)
  :ok = :erl_tar.extract(String.to_charlist(archive), [{:cwd, String.to_charlist(package)}])

  :ok =
    :erl_tar.extract(String.to_charlist(Path.join(package, "contents.tar.gz")), [
      :compressed,
      {:cwd, String.to_charlist(package)}
    ])

  File.mkdir_p!(Path.join(consumer, "config"))
  File.write!(Path.join(consumer, ".formatter.exs"), "[inputs: [\"{mix,.formatter}.exs\"]]\n")

  pins =
    case mode do
      "minimum" ->
        [
          ash: "3.43.0",
          spark: "2.7.6",
          decimal: "3.2.1",
          oaskit: "0.18.0",
          jsv: "0.28.0",
          plug: "1.21.0",
          # Earlier Jason releases exclude Decimal 3; this is the compatible floor.
          jason: "1.4.5"
        ]

      "integrations" ->
        [ash_json_api: "1.9.0", phoenix: "1.8.18", igniter: "0.6.29"]

      "locked" ->
        {lock, _} = Code.eval_file("mix.lock")

        Enum.map(
          [:ash_json_api, :phoenix, :igniter],
          &{&1, elem(Map.fetch!(lock, &1), 2)}
        )

      _ ->
        []
    end

  deps = [
    {:ash_oaskit, [path: package]}
    | Enum.map(pins, fn {name, version} -> {name, "== #{version}"} end)
  ]

  File.write!(Path.join(consumer, "mix.exs"), """
  defmodule Consumer.MixProject do
    use Mix.Project
    def project, do: [app: :consumer, version: "0.1.0", consolidate_protocols: false, deps: #{inspect(deps)}]
    def application, do: []
  end
  """)

  File.write!(
    Path.join(consumer, "config/config.exs"),
    "import Config\nconfig :ash, default_string_length_count: :codepoints\n"
  )

  integrations? = mode in ["integrations", "locked"]

  File.write!(Path.join(consumer, "verify.exs"), """
  defmodule Consumer.Resource do
    use Ash.Resource, domain: nil#{if integrations?, do: ", extensions: [AshJsonApi.Resource]"}
    attributes do
      uuid_primary_key :id
      attribute :name, :string, public?: true
    end
    actions do
      defaults [:read]
    end
    #{if integrations?, do: ~s(json_api do\n type "items"\n routes do\n base "/items"\n index :read\n end\n end)}
  end
  defmodule Consumer.Domain do
    use Ash.Domain, validate_config_inclusion?: false#{if integrations?, do: ", extensions: [AshJsonApi.Domain]"}
    resources do
      resource Consumer.Resource
    end
  end
  for {version, expected} <- [{"3.0", "3.0.3"}, {"3.1", "3.1.0"}] do
    spec = AshOaskit.spec(domains: [Consumer.Domain], version: version)
    {:ok, _} = AshOaskit.validate(spec)
    ^expected = spec["openapi"]
    true = Jason.decode!(Jason.encode!(spec)) === spec
    [%{"name" => tag}] = spec["tags"]
    edited = AshOaskit.SpecModifier.add_tags(spec, [%{name: tag, description: "Published"}, %{"name" => "Archive"}])
    [%{"name" => ^tag, "description" => "Published"}, %{"name" => "Archive"}] = edited["tags"]
    {:ok, _} = AshOaskit.validate(edited)
    true = edited["paths"] === spec["paths"]
    #{if integrations?, do: ~s|%{"get" => %{"responses" => %{"200" => _}}} = spec["paths"]["/items"]|, else: ~s|true = spec["paths"] == %{}|}
  end

  defmodule Consumer.ApiSpec do
    use AshOaskit, domains: [Consumer.Domain], cache: false

    @impl AshOaskit.Spec
    def modify_spec(spec) do
      [%{"name" => tag}] = spec["tags"]
      AshOaskit.SpecModifier.add_tag(spec, tag, description: "Published")
    end
  end
  defmodule Consumer.SpecRouter do
    use Plug.Router
    plug :match
    plug :dispatch
    use AshOaskit.Router, spec: Consumer.ApiSpec, open_api: "/openapi"
  end
  conn = Consumer.SpecRouter.call(Plug.Test.conn(:get, "/openapi.json"), [])
  200 = conn.status
  response = Jason.decode!(conn.resp_body)
  [%{"description" => "Published"}] = response["tags"]
  true = response === Consumer.ApiSpec.spec()

  #{if integrations? do
    ~S"""
    defmodule Consumer.Controller do
      @behaviour AshOaskit.OpenApiController
      use Phoenix.Controller, formats: [:json], layouts: []
      @impl AshOaskit.OpenApiController
      def openapi_operations do
        %{index: %{"operationId" => "health", "responses" => %{"200" => %{"description" => "Healthy"}}}}
      end
      def index(conn, _), do: json(conn, %{"ok" => true})
    end
    defmodule Consumer.Router do
      use Phoenix.Router
      get "/health", Consumer.Controller, :index
    end
    for version <- ["3.0", "3.1"] do
      spec = AshOaskit.spec(domains: [Consumer.Domain], router: Consumer.Router, version: version)
      "health" = spec["paths"]["/health"]["get"]["operationId"]
      {:ok, _} = AshOaskit.validate(spec)
    end
    result = Mix.Tasks.AshOaskit.Install.igniter(Igniter.new())
    [] = result.issues
    true = Enum.any?(Map.keys(result.rewrite.sources), &String.ends_with?(&1, "api_spec.ex"))
    """
  end}
  #{unless integrations?, do: "false = Enum.any?([AshJsonApi, Phoenix, Igniter], &Code.ensure_loaded?/1)"}
  false = Enum.any?([ExTLA.ModelChecker, Benchee, Benchee.Formatters.Markdown], &Code.ensure_loaded?/1)
  IO.puts("Packaged consumer verified: #{mode}")
  """)

  if mode == "locked", do: File.cp!("mix.lock", Path.join(consumer, "mix.lock"))
  run.(["deps.get"], consumer)
  audit.(consumer)

  if mode == "locked" do
    {original, _} = Code.eval_file("mix.lock")
    {resolved, _} = Code.eval_file(Path.join(consumer, "mix.lock"))
    unless original === resolved, do: Mix.raise("Locked consumer changed dependency resolution")
  end

  run.(["compile", "--warnings-as-errors"], consumer)
  run.(["run", "verify.exs"], consumer)
after
  File.rm_rf!(temp)
end
