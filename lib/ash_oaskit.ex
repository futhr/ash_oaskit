defmodule AshOaskit do
  @moduledoc """
  Generates OpenAPI 3.0 and 3.1 documents from Ash domains.

  ## Generate a document

  Call `spec/1` to build a fresh map with string keys. Ash resources provide
  component schemas. AshJsonApi routes and optional Phoenix controller
  annotations supply the operations in `"paths"`.

      spec = AshOaskit.spec(domains: [MyApp.Blog], version: "3.1")
      {:ok, validated} = AshOaskit.validate(spec)

  `:version` selects the OpenAPI format. `:api_version` sets the version
  of your own API in `"info"`. Generation checks local schema references.
  Call `validate/1` or `validate!/1` to validate the whole document.

  ## Serve and export the same document

  Define a spec module for each OpenAPI version you serve. The module
  implements the `Oaskit` behaviour and caches the result of `modify_spec/1`.

      defmodule MyAppWeb.ApiSpec do
        use AshOaskit, domains: [MyApp.Blog], title: "Blog API", api_version: "2.0.0"

        @impl AshOaskit.Spec
        def modify_spec(spec), do: Map.put(spec, "x-team", "Publishing")
      end

  In a Phoenix or Plug router, mount the module at `GET /openapi.json`.

      use AshOaskit.Router, spec: MyAppWeb.ApiSpec, open_api: "/openapi"

  Run `mix openapi.dump MyAppWeb.ApiSpec --pretty -o openapi.json` to export
  the document with the same customization. See `AshOaskit.Spec` for cache
  settings and `AshOaskit.Router` for serving multiple versions.

  ## Choose which resources to include

  The default `resource_scope: :all` includes schemas for every resource in
  the listed domains. Use `resource_scope: :routed` to start with resources
  that have JSON:API routes. Referenced relationships and embedded resources
  can still contribute schemas. Request bodies follow the routed action's
  accepted attributes and public arguments.
  """

  alias AshOaskit.OpenApi

  @doc """
  Defines an Oaskit-compatible spec module from Ash domains.

  Implements the `Oaskit` behaviour with a `spec/0` that generates (and
  caches) the OpenAPI spec for the configured domains, plus a default
  passthrough `c:AshOaskit.Spec.modify_spec/1`. Both are overridable,
  as are Oaskit's `cache/1`, `cache_variant/0`, and `jsv_opts/0`.

  See `AshOaskit.Spec` for the full option reference and examples.

  ## Examples

      defmodule MyAppWeb.ApiSpec do
        use AshOaskit,
          domains: [MyApp.Blog],
          title: "My API",
          api_version: "1.0.0"
      end

      MyAppWeb.ApiSpec.spec()
      # => %{"openapi" => "3.1.0", ...}
  """
  defmacro __using__(opts) do
    quote bind_quoted: [opts: opts] do
      use Oaskit

      @ash_oaskit_opts AshOaskit.Spec.validate_opts!(opts, __MODULE__)

      @behaviour AshOaskit.Spec

      @doc false
      @spec __ash_oaskit__() :: keyword()
      def __ash_oaskit__, do: @ash_oaskit_opts

      @impl Oaskit
      @doc """
      Returns the OpenAPI specification generated from the configured
      Ash domains (cached unless caching is disabled).
      """
      @spec spec() :: map()
      def spec, do: AshOaskit.Spec.build(__MODULE__, @ash_oaskit_opts)

      @impl AshOaskit.Spec
      @doc """
      Post-processes the generated spec. Default: passthrough.
      """
      @spec modify_spec(map()) :: map()
      def modify_spec(spec), do: spec

      defoverridable spec: 0, modify_spec: 1
    end
  end

  @doc """
  Generates a fresh OpenAPI document for the given domains.

  ## Options

    * `:domains` - List of Ash domains to include (required)
    * `:version` - OpenAPI version: "3.0" or "3.1" (default: "3.1")
    * `:title` - API title (default: "API")
    * `:api_version` - API version string (default: "1.0.0")
    * `:servers` - List of server URLs or server objects
    * `:group_by` - Tag operations by `:resource`, `:domain` or `:custom`
    * `:resource_scope` - Start with `:all` or `:routed` resources
    * `:description` - API description

  ## Examples

      iex> spec = AshOaskit.spec(domains: [AshOaskit.Test.Blog])
      ...> spec["openapi"]
      "3.1.0"

      iex> spec = AshOaskit.spec(domains: [AshOaskit.Test.Blog], version: "3.0")
      ...> spec["openapi"]
      "3.0.3"

      iex> spec = AshOaskit.spec(domains: [AshOaskit.Test.Blog], title: "My API")
      ...> spec["info"]["title"]
      "My API"

  ## Return Value

  Returns a map representing the complete OpenAPI specification that can be
  encoded to JSON or YAML.
  """
  defdelegate spec(opts), to: OpenApi

  @doc """
  Generate an OpenAPI 3.0 specification.

  Convenience function that calls `spec/1` with `version: "3.0"`.

  OpenAPI 3.0 uses `nullable: true` for simple fields that allow null.
  The enclosing schema’s `required` list controls whether a field may be omitted.

  ## Examples

      iex> spec = AshOaskit.spec_30(domains: [AshOaskit.Test.Blog])
      ...> spec["openapi"]
      "3.0.3"

  See `spec/1` for full options documentation.
  """
  defdelegate spec_30(opts), to: OpenApi

  @doc """
  Generate an OpenAPI 3.1 specification.

  Convenience function that calls `spec/1` with `version: "3.1"`.

  OpenAPI 3.1 uses `type: ["string", "null"]` for a nullable string.

  ## Examples

      iex> spec = AshOaskit.spec_31(domains: [AshOaskit.Test.Blog])
      ...> spec["openapi"]
      "3.1.0"

  See `spec/1` for full options documentation.
  """
  defdelegate spec_31(opts), to: OpenApi

  @doc """
  Check top-level tag names for uniqueness, then validate the document with Oaskit.

  Returns `{:ok, %Oaskit.Spec.OpenAPI{}}` on success or `{:error, error}` on failure.

  ## Examples

      spec = AshOaskit.spec(domains: [MyApp.Blog])
      {:ok, validated} = AshOaskit.validate(spec)

  """
  defdelegate validate(spec), to: OpenApi

  @doc """
  Check top-level tag names for uniqueness, then validate the document with Oaskit.

  Returns `%Oaskit.Spec.OpenAPI{}` on success or raises on failure.

  ## Examples

      spec = AshOaskit.spec(domains: [MyApp.Blog])
      validated = AshOaskit.validate!(spec)

  """
  defdelegate validate!(spec), to: OpenApi
end
