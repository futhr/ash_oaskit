defmodule AshOaskit.FilterBuilder do
  @moduledoc """
  Builds OpenAPI filter schemas for Ash resources.

  This module generates proper filter parameter schemas that describe the
  available filter operators for each resource attribute, matching the
  functionality provided by AshJsonApi.OpenApi.

  ## Overview

  JSON:API filtering uses the `filter` query parameter with a nested object
  structure. For example:

      GET /posts?filter[status]=published&filter[title][contains]=hello

  This module generates OpenAPI schemas that describe this structure.

  ## Filter Schema Structure

  The generated filter schema is a `deepObject` style query parameter:

      %{
        name: "filter",
        in: :query,
        style: :deepObject,
        explode: true,
        schema: %{
          type: :object,
          properties: %{
            "title" => %{...},
            "status" => %{...},
            "and" => %{...},
            "or" => %{...},
            "not" => %{...}
          }
        }
      }

  ## Supported Filter Operators

  ### Equality Operators
  - Direct value: `filter[field]=value`
  - `eq`: `filter[field][eq]=value`
  - `not_eq`: `filter[field][not_eq]=value`

  ### Comparison Operators
  - `gt`: Greater than
  - `gte`: Greater than or equal
  - `lt`: Less than
  - `lte`: Less than or equal

  ### Set Operators
  - `in`: `filter[field][in][]=value1&filter[field][in][]=value2`
  - Negate membership with the `not` boolean filter

  ### String Operators
  - `contains`: Substring match
  - `string_starts_with`: Prefix match
  - `string_ends_with`: Suffix match
  - Case-insensitive behavior comes from `:ci_string` fields

  ### Array Operators
  - `has`: Membership using the array's element type
  - `intersects`: Overlap with an array of the same element type

  ### Null Check
  - `is_nil`: `filter[field][is_nil]=true`

  ### Boolean Operators
  - `and`: Array of filter conditions (all must match)
  - `or`: Array of filter conditions (any must match)
  - `not`: Single filter condition (must not match)

  ## Integration with Generators

  This module is used by the V30 and V31 generators to create filter
  parameter schemas:

      filter_param = FilterBuilder.build_filter_parameter(resource)

  ## Configuration

  Filtering can be disabled per-resource via AshJsonApi DSL:

      json_api do
        derive_filter? false
      end

  This module respects that configuration when available.
  """

  alias Ash.Resource.Info, as: ResourceInfo
  alias Ash.Type.NewType
  alias AshOaskit.Config
  alias AshOaskit.Core.SchemaRef
  alias AshOaskit.SchemaBuilder.PropertyBuilders
  alias AshOaskit.TypeMapper

  @typedoc """
  Filter operator specification.

  Contains the JSON Schema for a single filter operator.
  """
  @type operator_schema :: map()

  @doc """
  Builds the complete filter query parameter for a resource.

  ## Parameters

  - `resource` - The Ash resource module
  - `:version` selects the OpenAPI version for attribute schemas.
  - `:recursive?` includes references to filter components for nested filters.

  ## Returns

  A map representing the OpenAPI parameter object for the `filter` query
  parameter, or `nil` if filtering is disabled for the resource.

  ## Examples

      iex> param = AshOaskit.FilterBuilder.build_filter_parameter(MyApp.Post)
      ...> param.name
      "filter"
      iex> param.in
      :query
  """
  @spec build_filter_parameter(module(), keyword()) :: map() | nil
  def build_filter_parameter(resource, opts \\ []) do
    if Config.derive_filter?(resource) do
      %{
        name: "filter",
        in: :query,
        required: false,
        style: :deepObject,
        explode: true,
        schema: build_filter_schema(resource, opts),
        description: "Filter criteria for #{resource_name(resource)} records"
      }
    else
      nil
    end
  end

  @doc """
  Builds the filter schema for a resource.

  This returns just the schema object without the parameter wrapper,
  useful for testing or custom parameter construction.

  ## Parameters

  - `resource` - The Ash resource module
  - `:version` selects the OpenAPI version for attribute schemas.
  - `:recursive?` includes references to filter components for nested filters.

  ## Returns

  A map representing the JSON Schema for the filter object.
  """
  @spec build_filter_schema(module(), keyword()) :: map()
  def build_filter_schema(resource, opts \\ []) do
    attribute_filters = build_attribute_filters(resource, opts)
    boolean_filters = build_boolean_filters(filter_reference(resource, opts))

    relationships =
      resource
      |> ResourceInfo.public_relationships()
      |> Enum.filter(&filterable_relationship?(resource, &1))
      |> Map.new(
        &{Config.json_field_name(resource, &1.name), filter_reference(&1.destination, opts)}
      )

    properties = attribute_filters |> Map.merge(relationships) |> Map.merge(boolean_filters)

    %{
      type: :object,
      properties: properties,
      additionalProperties: false
    }
  end

  @doc """
  Builds filter properties for all filterable attributes.

  ## Parameters

  - `resource` - The Ash resource module

  ## Returns

  A map of attribute name to filter schema.
  """
  @spec build_attribute_filters(module(), keyword()) :: map()
  def build_attribute_filters(resource, opts \\ []) do
    resource
    |> get_filterable_attributes()
    |> Map.new(fn attr ->
      {Config.json_field_name(resource, attr.name), build_attribute_filter_schema(attr, opts)}
    end)
  end

  @doc """
  Builds the filter schema for a single attribute.

  The schema allows either a direct value or an object with operators.

  ## Parameters

  - `attr` - The attribute struct

  ## Returns

  A JSON Schema for the attribute's filter.
  """
  @spec build_attribute_filter_schema(map(), keyword()) :: map()
  def build_attribute_filter_schema(attr, opts \\ []) do
    base_type_schema = PropertyBuilders.type_to_schema(attr.type, opts)
    operators = operators_for_type(attr.type)

    operator_properties =
      Map.new(operators, fn op -> {to_string(op), operator_schema(op, base_type_schema)} end)

    # Allow either direct value or operator object
    %{
      if(base_type_schema[:type] == :object or base_type_schema == %{}, do: :anyOf, else: :oneOf) =>
        [
          base_type_schema,
          %{
            type: :object,
            properties: operator_properties,
            additionalProperties: false
          }
        ]
    }
  end

  # Gets filterable attributes from a resource
  @spec get_filterable_attributes(module()) :: [map()]
  defp get_filterable_attributes(resource) do
    aggregates =
      Enum.map(ResourceInfo.public_aggregates(resource), fn aggregate ->
        resolved = PropertyBuilders.resolve_aggregate(resource, aggregate)
        {type, constraints} = resolved.resolved_type
        resolved |> Map.put(:type, type) |> Map.put(:constraints, constraints)
      end)

    (ResourceInfo.public_attributes(resource) ++
       ResourceInfo.public_calculations(resource) ++ aggregates)
    |> Enum.filter(&Config.show_field?(resource, &1))
    |> Enum.reject(fn attr -> Map.get(attr, :filterable?, true) == false end)
  end

  defp normalize_type({:array, inner}), do: {:array, normalize_type(inner)}

  defp normalize_type(type) when is_atom(type) do
    if NewType.new_type?(type) do
      normalize_type(NewType.subtype_of(type))
    else
      TypeMapper.normalize_type(type)
    end
  end

  defp normalize_type(_), do: :string

  # Returns available operators for a type
  @base_ops [:eq, :not_eq, :in, :is_nil]
  @string_ops @base_ops ++
                [:contains, :string_starts_with, :string_ends_with]
  @comparable_ops @base_ops ++ [:gt, :gte, :lt, :lte]
  @boolean_ops [:eq, :not_eq, :is_nil]
  @array_ops [:eq, :not_eq, :is_nil, :has, :intersects]

  @type_operators %{
    string: @string_ops,
    ci_string: @string_ops,
    integer: @comparable_ops,
    float: @comparable_ops,
    decimal: @comparable_ops,
    date: @comparable_ops,
    time: @comparable_ops,
    datetime: @comparable_ops,
    utc_datetime: @comparable_ops,
    utc_datetime_usec: @comparable_ops,
    naive_datetime: @comparable_ops,
    boolean: @boolean_ops
  }

  @spec operators_for_type(atom() | tuple()) :: [atom()]
  defp operators_for_type(type) do
    operators =
      case normalize_type(type) do
        {:array, _} -> @array_ops
        t -> Map.get(@type_operators, t, @base_ops)
      end

    Enum.filter(operators, fn op ->
      Ash.Filter.get_operator(op) != nil or
        Ash.Filter.get_predicate_function(op, nil, true) != nil
    end)
  end

  # Builds schema for a specific operator
  @spec operator_schema(atom(), map()) :: map()
  defp operator_schema(:eq, base_schema), do: base_schema
  defp operator_schema(:not_eq, base_schema), do: base_schema
  defp operator_schema(:gt, base_schema), do: base_schema
  defp operator_schema(:gte, base_schema), do: base_schema
  defp operator_schema(:lt, base_schema), do: base_schema
  defp operator_schema(:lte, base_schema), do: base_schema
  defp operator_schema(:contains, _), do: %{type: :string}
  defp operator_schema(:string_starts_with, _), do: %{type: :string}
  defp operator_schema(:string_ends_with, _), do: %{type: :string}
  defp operator_schema(:has, %{items: items}), do: items
  defp operator_schema(:intersects, base_schema), do: base_schema
  defp operator_schema(:is_nil, _), do: %{type: :boolean}
  defp operator_schema(:in, base_schema), do: %{type: :array, items: base_schema}
  defp operator_schema(_, base_schema), do: base_schema

  # Builds boolean filter operators (and, or, not)
  @spec build_boolean_filters(map()) :: map()
  defp build_boolean_filters(filter) do
    %{
      "and" => %{
        type: :array,
        items: filter,
        description: "All conditions must match"
      },
      "or" => %{
        type: :array,
        items: filter,
        description: "Any condition must match"
      },
      "not" => %{
        type: :object,
        allOf: [filter],
        description: "Condition must not match"
      }
    }
  end

  defp filterable_relationship?(resource, relationship) do
    Config.show_field?(resource, relationship) and Map.get(relationship, :filterable?, true) and
      Config.derive_filter?(relationship.destination)
  end

  defp filter_reference(resource, opts) do
    if Keyword.get(opts, :recursive?, false),
      # Keep the object type explicit so Oaskit's parameter precaster does not
      # recursively expand relationship cycles while summarizing scalar types.
      do: %{
        type: :object,
        allOf: [SchemaRef.schema_ref("#{Config.resource_display_name(resource)}Filter")]
      },
      else: %{type: :object}
  end

  @spec resource_name(module()) :: String.t()
  defp resource_name(resource) do
    Config.resource_display_name(resource)
  end
end
