defmodule AshOaskit.OpenApi do
  @moduledoc """
  Generates and validates OpenAPI documents for Ash domains.

  Most applications should call the equivalent functions on `AshOaskit` or define
  a cached spec module with `use AshOaskit`. This lower-level module owns version
  selection and Oaskit normalization.

  ## Version Selection

  ```
  spec(opts)
       │
       ├── version: "3.1" ──▶ V31.generate/2
       │
       └── version: "3.0" ──▶ V30.generate/2
  ```

  Pass `:version` explicitly or configure `config :ash_oaskit, version: "3.1"`.
  OpenAPI 3.1 is the default.

  ## Example

      spec = AshOaskit.OpenApi.spec(domains: [MyApp.Blog])
      json = Oaskit.SpecDumper.to_json!(spec, pretty: true)

  ## Version-Specific Differences

  | Feature | OpenAPI 3.0 | OpenAPI 3.1 |
  |---------|-------------|-------------|
  | Nullable | `nullable: true` | `type: ["string", "null"]` |
  | Examples | `example` only | `example` and `examples` |
  | JSON Schema | Extended Wright Draft 00 subset | Draft 2020-12 aligned |
  """

  alias AshOaskit.Core.JsonKeys
  alias AshOaskit.Generators.{V30, V31}
  alias AshOaskit.TagBuilder

  @doc """
  Generate an OpenAPI specification for the given domains.

  The generated spec is normalized through `Oaskit.normalize_spec!/1` to ensure
  canonical form with proper key ordering and structure.

  ## Options

    * `:domains` - List of Ash domains to include (required)
    * `:version` - OpenAPI version: "3.0" or "3.1" (default from config or "3.1")
    * `:title` - API title
    * `:api_version` - API version string
    * `:servers` - List of server URLs
    * `:description` - API description

  ## Examples

      iex> spec = AshOaskit.OpenApi.spec(domains: [AshOaskit.Test.Blog])
      ...> spec["openapi"]
      "3.1.0"

      iex> spec = AshOaskit.OpenApi.spec(domains: [AshOaskit.Test.Blog], version: "3.0")
      ...> spec["openapi"]
      "3.0.3"

      iex> spec = AshOaskit.OpenApi.spec(domains: [AshOaskit.Test.Blog], title: "Test API")
      ...> spec["info"]["title"]
      "Test API"

  """
  @spec spec(keyword()) :: map()
  def spec(opts \\ []) do
    version = Keyword.get(opts, :version, default_version())
    domains = opts |> Keyword.get(:domains, []) |> List.wrap()

    if domains == [] do
      raise ArgumentError, "at least one domain must be specified via :domains option"
    end

    raw_spec =
      case version do
        v when v in ["3.1", "3.1.0"] ->
          V31.generate(domains, opts)

        v when v in ["3.0", "3.0.0", "3.0.3"] ->
          V30.generate(domains, opts)

        other ->
          raise ArgumentError, """
          Unsupported OpenAPI version: #{inspect(other)}

          Supported versions:
            - "3.0", "3.0.0", or "3.0.3" for OpenAPI 3.0
            - "3.1" or "3.1.0" for OpenAPI 3.1 (default)

          Example:
            AshOaskit.spec(domains: [MyDomain], version: "3.1")
          """
      end

    normalize_spec!(raw_spec)
  end

  @doc false
  @spec normalize_spec!(map()) :: map()
  def normalize_spec!(spec) do
    spec = spec |> JsonKeys.validate!() |> Oaskit.normalize_spec!()
    validate_tag_names!(spec)
    AshOaskit.SchemaBuilder.validate_refs!(spec, spec["components"]["schemas"])
    spec
  end

  @doc """
  Generate an OpenAPI 3.0 specification.

  Shorthand for `spec(Keyword.put(opts, :version, "3.0"))`.
  """
  @spec spec_30(keyword()) :: map()
  def spec_30(opts \\ []) do
    opts
    |> Keyword.put(:version, "3.0")
    |> spec()
  end

  @doc """
  Generate an OpenAPI 3.1 specification.

  Shorthand for `spec(Keyword.put(opts, :version, "3.1"))`.
  """
  @spec spec_31(keyword()) :: map()
  def spec_31(opts \\ []) do
    opts
    |> Keyword.put(:version, "3.1")
    |> spec()
  end

  @doc """
  Check top-level tag names for uniqueness, then validate the document with Oaskit.

  Returns `{:ok, %Oaskit.Spec.OpenAPI{}}` on success or `{:error, error}` on failure.
  The spec should already be normalized (as returned by `spec/1`).

  ## Examples

      iex> spec = AshOaskit.OpenApi.spec(domains: [AshOaskit.Test.Blog])
      ...> {:ok, validated} = AshOaskit.OpenApi.validate(spec)
      ...> validated.__struct__
      Oaskit.Spec.OpenAPI

  """
  @spec validate(map()) :: {:ok, struct()} | {:error, term()}
  def validate(spec) when is_map(spec) do
    with :ok <- TagBuilder.validate_names(Map.get(spec, "tags", [])) do
      Oaskit.SpecValidator.validate(spec)
    end
  end

  @doc """
  Check top-level tag names for uniqueness, then validate the document with Oaskit.

  Returns `%Oaskit.Spec.OpenAPI{}` on success or raises on failure.
  The spec should already be normalized (as returned by `spec/1`).

  ## Examples

      iex> spec = AshOaskit.OpenApi.spec(domains: [AshOaskit.Test.Blog])
      ...> validated = AshOaskit.OpenApi.validate!(spec)
      ...> validated.__struct__
      Oaskit.Spec.OpenAPI

  """
  @spec validate!(map()) :: struct()
  def validate!(spec) when is_map(spec) do
    validate_tag_names!(spec)
    Oaskit.SpecValidator.validate!(spec)
  end

  defp validate_tag_names!(spec) do
    case TagBuilder.validate_names(Map.get(spec, "tags", [])) do
      :ok -> :ok
      {:error, error} -> raise error
    end
  end

  @doc """
  Convert a spec to a JSON-encodable map.

  Handles Oaskit structs by normalizing through Oaskit to produce a plain map.
  Plain maps are returned unchanged; this function does not encode or decode JSON.
  """
  @spec to_map(map()) :: map()
  def to_map(spec) when is_struct(spec) do
    spec |> JsonKeys.validate!() |> Oaskit.normalize_spec!()
  end

  def to_map(spec) when is_map(spec), do: spec

  # Get the default OpenAPI version from application config
  defp default_version do
    Application.get_env(:ash_oaskit, :version, "3.1")
  end
end
