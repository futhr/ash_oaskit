defmodule AshOaskit.FilterBuilderTest do
  @moduledoc false

  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias AshOaskit.FilterBuilder

  test "documented operators are accepted by Ash's public filter parser" do
    for {field, type, sample} <- [
          {:title, :string, "hello"},
          {:view_count, :integer, 1},
          {:tags, {:array, :string}, "tag"}
        ] do
      [_, object] = FilterBuilder.build_attribute_filter_schema(%{type: type}).oneOf

      for {operator, _} <- object.properties do
        value =
          cond do
            operator == "is_nil" -> true
            operator == "in" or (field == :tags and operator != "has") -> [sample]
            true -> sample
          end

        assert {:ok, _} =
                 Ash.Filter.parse_input(AshOaskit.Test.Post, %{field => %{operator => value}})
      end
    end
  end

  test "filter schemas include calculations, aggregates and recursive relationships" do
    spec = AshOaskit.spec(domains: [AshOaskit.Test.Publishing])
    schemas = spec["components"]["schemas"]
    assert schemas["AuthorFilter"]["properties"]["full_name"]
    assert schemas["AuthorFilter"]["properties"]["total_articles"]

    validator =
      schemas["ArticleFilter"] |> Map.put("components", spec["components"]) |> JSV.build!()

    assert {:ok, _} =
             JSV.validate(%{"author" => %{"first_name" => %{"contains" => "A"}}}, validator)

    assert {:error, _} =
             JSV.validate(%{"and" => [%{"title" => %{"icontains" => "A"}}]}, validator)
  end

  describe "resource-level derive_filter? false" do
    for version <- ["3.0", "3.1"] do
      test "omits its filter and relationships to it in #{version}" do
        spec = AshOaskit.spec(domains: [AshOaskit.Test.Kennel], version: unquote(version))
        schemas = spec["components"]["schemas"]
        pet_filter_properties = schemas["PetFilter"]["properties"]

        refute Map.has_key?(schemas, "OwnerFilter")
        refute filter_parameter(spec, "/owners")

        assert pet_filter_properties["name"]
        refute Map.has_key?(pet_filter_properties, "owner")
        refute Map.has_key?(filter_parameter(spec, "/pets")["schema"]["properties"], "owner")
      end
    end

    defp filter_parameter(spec, path) do
      Enum.find(spec["paths"][path]["get"]["parameters"], &(&1["name"] == "filter"))
    end
  end

  describe "build_filter_parameter/2" do
    test "returns parameter with correct name" do
      param = FilterBuilder.build_filter_parameter(AshOaskit.Test.Post)

      assert param.name == "filter"
    end

    test "returns parameter in query location" do
      param = FilterBuilder.build_filter_parameter(AshOaskit.Test.Post)

      assert param.in == :query
    end

    test "returns optional parameter" do
      param = FilterBuilder.build_filter_parameter(AshOaskit.Test.Post)

      assert param.required == false
    end

    test "uses deepObject style" do
      param = FilterBuilder.build_filter_parameter(AshOaskit.Test.Post)

      assert param.style == :deepObject
    end

    test "enables explode" do
      param = FilterBuilder.build_filter_parameter(AshOaskit.Test.Post)

      assert param.explode == true
    end

    test "includes schema" do
      param = FilterBuilder.build_filter_parameter(AshOaskit.Test.Post)

      assert is_map(param.schema)
      assert param.schema.type == :object
    end

    test "includes description" do
      param = FilterBuilder.build_filter_parameter(AshOaskit.Test.Post)

      assert is_binary(param.description)
      assert String.contains?(param.description, "Post")
    end
  end

  describe "build_filter_schema/2" do
    test "returns object type" do
      schema = FilterBuilder.build_filter_schema(AshOaskit.Test.Post)

      assert schema.type == :object
    end

    test "has properties for attributes" do
      schema = FilterBuilder.build_filter_schema(AshOaskit.Test.Post)

      assert Map.has_key?(schema.properties, "title")
      assert Map.has_key?(schema.properties, "body")
    end

    test "has boolean operators" do
      schema = FilterBuilder.build_filter_schema(AshOaskit.Test.Post)

      assert Map.has_key?(schema.properties, "and")
      assert Map.has_key?(schema.properties, "or")
      assert Map.has_key?(schema.properties, "not")
    end

    test "disallows additional properties" do
      schema = FilterBuilder.build_filter_schema(AshOaskit.Test.Post)

      assert schema.additionalProperties == false
    end
  end

  describe "build_attribute_filters/1" do
    test "includes public attributes" do
      filters = FilterBuilder.build_attribute_filters(AshOaskit.Test.Post)

      assert Map.has_key?(filters, "title")
      assert Map.has_key?(filters, "body")
      assert Map.has_key?(filters, "status")
    end

    test "includes multiple attribute types" do
      filters = FilterBuilder.build_attribute_filters(AshOaskit.Test.Post)

      # String
      assert Map.has_key?(filters, "title")
      # Integer
      assert Map.has_key?(filters, "view_count")
      # Float
      assert Map.has_key?(filters, "rating")
      # Boolean
      assert Map.has_key?(filters, "is_featured")
    end

    test "excludes non-public attributes" do
      filters = FilterBuilder.build_attribute_filters(AshOaskit.Test.Post)

      refute Map.has_key?(filters, "internal_notes")
    end
  end

  describe "build_attribute_filter_schema/1" do
    test "allows direct value" do
      attr = %{name: :title, type: :string}
      schema = FilterBuilder.build_attribute_filter_schema(attr)

      assert Map.has_key?(schema, :oneOf)
      # First option is direct value
      direct = Enum.find(schema.oneOf, &(&1.type == :string))
      assert direct != nil
    end

    test "allows operator object" do
      attr = %{name: :title, type: :string}
      schema = FilterBuilder.build_attribute_filter_schema(attr)

      # Second option is operator object
      operator_obj = Enum.find(schema.oneOf, &(&1.type == :object))
      assert operator_obj != nil
      assert Map.has_key?(operator_obj.properties, "eq")
    end
  end

  describe "string type operators" do
    setup do
      attr = %{name: :title, type: :string}
      schema = FilterBuilder.build_attribute_filter_schema(attr)
      operator_obj = Enum.find(schema.oneOf, &(&1.type == :object))
      {:ok, operators: operator_obj.properties}
    end

    test "includes eq operator", %{operators: ops} do
      assert Map.has_key?(ops, "eq")
      assert ops["eq"].type == :string
    end

    test "includes ne operator", %{operators: ops} do
      assert Map.has_key?(ops, "not_eq")
    end

    test "includes contains operator", %{operators: ops} do
      assert Map.has_key?(ops, "contains")
      assert ops["contains"].type == :string
    end

    test "includes starts_with operator", %{operators: ops} do
      assert Map.has_key?(ops, "string_starts_with")
    end

    test "includes ends_with operator", %{operators: ops} do
      assert Map.has_key?(ops, "string_ends_with")
    end

    test "does not invent case-insensitive operator aliases", %{operators: ops} do
      refute Map.has_key?(ops, "icontains")
      refute Map.has_key?(ops, "istarts_with")
      refute Map.has_key?(ops, "iends_with")
    end

    test "includes in operator", %{operators: ops} do
      assert Map.has_key?(ops, "in")
      assert ops["in"].type == :array
    end

    test "includes is_nil operator", %{operators: ops} do
      assert Map.has_key?(ops, "is_nil")
      assert ops["is_nil"].type == :boolean
    end
  end

  describe "numeric type operators" do
    setup do
      attr = %{name: :count, type: :integer}
      schema = FilterBuilder.build_attribute_filter_schema(attr)
      operator_obj = Enum.find(schema.oneOf, &(&1.type == :object))
      {:ok, operators: operator_obj.properties}
    end

    test "includes comparison operators", %{operators: ops} do
      assert Map.has_key?(ops, "gt")
      assert Map.has_key?(ops, "gte")
      assert Map.has_key?(ops, "lt")
      assert Map.has_key?(ops, "lte")
    end

    test "comparison operators use correct type", %{operators: ops} do
      assert ops["gt"].type == :integer
      assert ops["gte"].type == :integer
    end

    test "does not include string operators", %{operators: ops} do
      refute Map.has_key?(ops, "contains")
      refute Map.has_key?(ops, "starts_with")
    end
  end

  describe "boolean type operators" do
    setup do
      attr = %{name: :active, type: :boolean}
      schema = FilterBuilder.build_attribute_filter_schema(attr)
      operator_obj = Enum.find(schema.oneOf, &(&1.type == :object))
      {:ok, operators: operator_obj.properties}
    end

    test "includes only eq, ne, is_nil", %{operators: ops} do
      assert Map.has_key?(ops, "eq")
      assert Map.has_key?(ops, "not_eq")
      assert Map.has_key?(ops, "is_nil")
    end

    test "does not include comparison operators", %{operators: ops} do
      refute Map.has_key?(ops, "gt")
      refute Map.has_key?(ops, "contains")
    end
  end

  describe "date/time type operators" do
    setup do
      attr = %{name: :created_at, type: :utc_datetime}
      schema = FilterBuilder.build_attribute_filter_schema(attr)
      operator_obj = Enum.find(schema.oneOf, &(&1.type == :object))
      {:ok, operators: operator_obj.properties}
    end

    test "includes comparison operators", %{operators: ops} do
      assert Map.has_key?(ops, "gt")
      assert Map.has_key?(ops, "gte")
      assert Map.has_key?(ops, "lt")
      assert Map.has_key?(ops, "lte")
    end

    test "uses date-time format", %{operators: ops} do
      assert ops["eq"].format == :"date-time"
    end
  end

  describe "array type operators" do
    setup do
      attr = %{name: :tags, type: {:array, :string}}
      schema = FilterBuilder.build_attribute_filter_schema(attr)
      operator_obj = Enum.find(schema.oneOf, &(&1.type == :object))
      {:ok, operators: operator_obj.properties}
    end

    test "includes array membership", %{operators: ops} do
      assert ops["has"].type == :string
    end

    test "includes array intersection", %{operators: ops} do
      assert ops["intersects"].type == :array
      assert ops["intersects"].items.type == :string
      refute Map.has_key?(ops, "has_all")
    end
  end

  describe "boolean filter operators (and/or/not)" do
    test "and operator is array of objects" do
      schema = FilterBuilder.build_filter_schema(AshOaskit.Test.Post)

      and_schema = schema.properties["and"]
      assert and_schema.type == :array
      assert and_schema.items.type == :object
    end

    test "or operator is array of objects" do
      schema = FilterBuilder.build_filter_schema(AshOaskit.Test.Post)

      or_schema = schema.properties["or"]
      assert or_schema.type == :array
    end

    test "not operator is object" do
      schema = FilterBuilder.build_filter_schema(AshOaskit.Test.Post)

      not_schema = schema.properties["not"]
      assert not_schema.type == :object
    end

    test "boolean operators have descriptions" do
      schema = FilterBuilder.build_filter_schema(AshOaskit.Test.Post)

      assert schema.properties["and"].description != nil
      assert schema.properties["or"].description != nil
      assert schema.properties["not"].description != nil
    end
  end

  describe "type mapping" do
    test "maps Ash.Type.String" do
      attr = %{name: :name, type: Ash.Type.String}
      schema = FilterBuilder.build_attribute_filter_schema(attr)

      direct = Enum.find(schema.oneOf, &(&1.type == :string))
      assert direct != nil
    end

    test "maps Ash.Type.Integer" do
      attr = %{name: :count, type: Ash.Type.Integer}
      schema = FilterBuilder.build_attribute_filter_schema(attr)

      direct = Enum.find(schema.oneOf, &(&1.type == :integer))
      assert direct != nil
    end

    test "maps Ash.Type.Boolean" do
      attr = %{name: :active, type: Ash.Type.Boolean}
      schema = FilterBuilder.build_attribute_filter_schema(attr)

      direct = Enum.find(schema.oneOf, &(&1.type == :boolean))
      assert direct != nil
    end

    test "maps Ash.Type.UUID" do
      attr = %{name: :id, type: Ash.Type.UUID}
      schema = FilterBuilder.build_attribute_filter_schema(attr)

      direct =
        Enum.find(schema.oneOf, fn s ->
          s.type == :string and s[:format] == :uuid
        end)

      assert direct != nil
    end

    test "maps date types with format" do
      attr = %{name: :date, type: :date}
      schema = FilterBuilder.build_attribute_filter_schema(attr)

      direct =
        Enum.find(schema.oneOf, fn s ->
          s.type == :string and s[:format] == :date
        end)

      assert direct != nil
    end
  end

  describe "edge cases" do
    test "handles resource with minimal attributes" do
      param = FilterBuilder.build_filter_parameter(AshOaskit.Test.Comment)

      assert param != nil
      assert param.schema.properties["content"] != nil
    end

    test "unmapped types warn and leave the direct value and equality operand unconstrained" do
      for version <- ["3.0", "3.1"],
          {type, label} <- [
            {:unknown_type, ":unknown_type"},
            {{:custom, "something"}, ":custom"},
            {123, "123"}
          ] do
        attr = %{name: :unknown, type: type}

        {schema, log} =
          with_log(fn -> FilterBuilder.build_attribute_filter_schema(attr, version: version) end)

        assert log =~ "no JSON Schema mapping for #{label}"
        assert [direct, operators] = schema.anyOf
        assert direct == %{}
        assert operators.properties["eq"] == %{}
        assert operators.properties["is_nil"] == %{type: :boolean}
        assert operators.additionalProperties == false
      end
    end

    test "string filters constrain direct values and operator arguments" do
      schema = FilterBuilder.build_attribute_filter_schema(%{name: :title, type: :string})

      assert [%{type: :string}, operators] = schema.oneOf
      assert operators.properties["contains"] == %{type: :string}
      assert operators.properties["in"] == %{type: :array, items: %{type: :string}}
      assert operators.additionalProperties == false
    end

    test "nested arrays keep the inner array as the operand of has" do
      attr = %{name: :nested, type: {:array, {:array, :string}}}
      schema = FilterBuilder.build_attribute_filter_schema(attr)

      assert [direct, operators] = schema.oneOf
      assert direct == %{type: :array, items: %{type: :array, items: %{type: :string}}}
      assert operators.properties["has"] == direct.items
    end
  end

  describe "array operator schemas" do
    test "intersects accepts a flat array of element values" do
      attr = %{name: :tags, type: {:array, :string}}
      schema = FilterBuilder.build_attribute_filter_schema(attr)
      operator_obj = Enum.find(schema.oneOf, &(&1.type == :object))

      has_any = operator_obj.properties["intersects"]
      assert has_any.type == :array
      assert has_any.items.type == :string
    end

    test "has accepts a typed integer element" do
      attr = %{name: :tags, type: {:array, :integer}}
      schema = FilterBuilder.build_attribute_filter_schema(attr)
      operator_obj = Enum.find(schema.oneOf, &(&1.type == :object))

      assert operator_obj.properties["has"].type == :integer
    end
  end
end
