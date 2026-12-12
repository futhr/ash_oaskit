defmodule AshOaskit.Generators.Generator do
  @moduledoc """
  Builds an OpenAPI document from Ash domains and optional Phoenix routes.

  The generator gathers routes once and shares them with the path and schema
  builders so request bodies and their components use the same action inputs.

  ## Usage

      spec = Generator.generate([MyApp.Domain], version: "3.1", title: "My API")

  ## Options

  | Option | Type | Description |
  |--------|------|-------------|
  | `:version` | `"3.0"` or `"3.1"` | OpenAPI version (required) |
  | `:title` | string | API title |
  | `:api_version` | string | API version |
  | `:description` | string | API description |
  | `:terms_of_service` | string | Terms URL |
  | `:contact` | map | Contact info |
  | `:license` | map | License info |
  | `:servers` | list | Server URLs |
  | `:security` | list | Security requirements |
  | `:router` | module | Phoenix router for controller introspection |
  | `:modify_open_api` | function or MFA | Post-processing hook for spec customization |
  | `:group_by` | `:resource`, `:domain` or `:custom` | How to tag operations |
  | `:resource_scope` | `:all` or `:routed` | Which resources seed schemas and tags (default `:all`) |

  ## Resource scope

  `:all` starts with every resource in the listed domains. `:routed` starts
  with resources that contribute JSON:API routes. In both cases the schema
  builder follows relationships and embedded resources to include referenced
  schemas. Resource tags use the starting set. Domain tags use the listed
  domains.
  """

  alias AshOaskit.Config
  alias AshOaskit.Generators.InfoBuilder
  alias AshOaskit.Generators.PathBuilder
  alias AshOaskit.PhoenixIntrospection
  alias AshOaskit.RouteGathering
  alias AshOaskit.SchemaBuilder
  alias AshOaskit.SpecModifier
  alias AshOaskit.TagBuilder

  require Logger

  @type opts :: keyword()

  @doc """
  Builds the document before key normalization. Use `AshOaskit.spec/1`
  for the final string-keyed document.

      iex> raw = Generator.generate([AshOaskit.Test.Blog], version: "3.1")
      ...> {raw.openapi, raw.tags}
      {"3.1.0", [%{name: "Post"}, %{name: "Comment"}]}
  """
  @spec generate(list(module()), opts()) :: map()
  def generate(domains, opts) do
    opts = prepare_context(domains, opts)

    opts =
      Keyword.put_new_lazy(opts, :group_by, fn ->
        TagBuilder.get_default_grouping(domains)
      end)

    version = Keyword.fetch!(opts, :version)
    openapi_version = if version == "3.0", do: "3.0.3", else: "3.1.0"

    %{
      openapi: openapi_version,
      info: InfoBuilder.build_info(opts),
      servers: InfoBuilder.build_servers(opts),
      paths: PathBuilder.build_paths(domains, opts),
      components: build_components(domains, opts),
      tags: build_all_tags(domains, opts),
      security: Keyword.get(opts, :security),
      externalDocs: Keyword.get(opts, :external_docs)
    }
    |> Map.reject(fn {_, value} -> is_nil(value) end)
    |> apply_modify_hook(opts)
    |> validate_local_schema_refs!()
  end

  @doc """
  Builds components (schemas) from domains.

  Generates schema definitions for all resources in the provided domains,
  using the appropriate type mapper for the OpenAPI version.

  ## Parameters

  - `domains` - List of Ash domain modules
  - `opts` - Options including `:version`

  ## Returns

  A components object containing schemas.
  """
  @spec build_components(list(module()), opts()) :: map()
  def build_components(domains, opts) do
    opts = prepare_context(domains, opts)
    version = Keyword.fetch!(opts, :version)
    input_actions = collect_input_actions(Keyword.fetch!(opts, :route_pairs))

    builder =
      opts
      |> Keyword.fetch!(:seed_resources)
      |> Enum.reduce(SchemaBuilder.new(version: version), fn resource, builder ->
        SchemaBuilder.add_resource_schemas(builder, resource,
          input_actions_by_resource: input_actions
        )
      end)

    components = SchemaBuilder.to_components(builder)

    if components.schemas == %{},
      do: components,
      else: AshOaskit.ErrorSchemas.add_error_components(components)
  end

  defp prepare_context(domains, opts) do
    opts =
      Keyword.put_new_lazy(opts, :route_pairs, fn ->
        domains |> Enum.flat_map(&RouteGathering.routes_with_paths/1) |> Enum.uniq()
      end)

    Keyword.put_new_lazy(opts, :seed_resources, fn ->
      case Keyword.get(opts, :resource_scope, :all) do
        :all ->
          domains |> Enum.flat_map(&Config.domain_resources/1) |> Enum.uniq()

        :routed ->
          opts
          |> Keyword.fetch!(:route_pairs)
          |> Enum.map(fn {_, route} -> route.resource end)
          |> Enum.uniq()
      end
    end)
  end

  # Collects {action, route} pairs per resource for every route that
  # carries a request body, so components contain exactly the input
  # schemas the operations reference
  defp collect_input_actions(route_pairs) do
    route_pairs
    |> Enum.map(&elem(&1, 1))
    |> Enum.filter(&body_bearing_route?/1)
    |> Enum.group_by(& &1.resource)
    |> Map.new(fn {resource, routes} ->
      {resource, routes |> Enum.map(&{&1.action, &1}) |> Enum.uniq()}
    end)
  end

  defp body_bearing_route?(%{type: type}) when type in [:post, :patch], do: true
  defp body_bearing_route?(%{type: :route, method: method}), do: method not in [:get, :delete]
  defp body_bearing_route?(_), do: false

  defp build_all_tags(domains, opts) do
    domain_tags =
      if Keyword.get(opts, :group_by) in [:domain, :custom] do
        TagBuilder.build_tags(domains, opts)
      else
        opts |> Keyword.fetch!(:seed_resources) |> InfoBuilder.build_resource_tags()
      end

    controller_tags =
      case Keyword.get(opts, :router) do
        nil -> []
        router -> PhoenixIntrospection.extract_tags(router)
      end

    merged_tags = domain_tags ++ controller_tags

    case merged_tags do
      [] -> nil
      tags -> Enum.uniq_by(tags, &(&1[:name] || &1["name"]))
    end
  end

  # Applies the modify_open_api hook if provided
  defp apply_modify_hook(spec, opts) do
    case Keyword.get(opts, :modify_open_api) do
      nil ->
        spec

      {mod, fun, args} when is_atom(mod) and is_atom(fun) and is_list(args) ->
        SpecModifier.apply_modifier(spec, {mod, fun, args})

      fun when is_function(fun, 1) ->
        SpecModifier.apply_modifier(spec, fun)

      modifiers when is_list(modifiers) ->
        SpecModifier.apply_modifier(spec, modifiers)

      other ->
        Logger.warning(fn ->
          "AshOaskit: ignoring invalid modify_open_api hook: #{inspect(other)}"
        end)

        spec
    end
  end

  defp validate_local_schema_refs!(spec) do
    components = spec[:components] || spec["components"] || %{}
    SchemaBuilder.validate_refs!(spec, components[:schemas] || components["schemas"] || %{})
    spec
  end
end
