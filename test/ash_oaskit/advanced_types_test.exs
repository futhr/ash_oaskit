defmodule AshOaskit.AdvancedTypesTest do
  @moduledoc false

  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias AshOaskit.TypeMapper

  defp mock_attr(type, opts \\ []) do
    %{
      name: Keyword.get(opts, :name, :test_field),
      type: type,
      allow_nil?: Keyword.get(opts, :allow_nil?, true),
      constraints: Keyword.get(opts, :constraints, []),
      description: Keyword.get(opts, :description)
    }
  end

  describe "file type mapping" do
    test "a nullable file keeps the byte format in both versions" do
      attr = mock_attr(:file)
      schema_30 = TypeMapper.to_json_schema_30(attr)
      schema_31 = TypeMapper.to_json_schema_31(attr)

      assert %{"type" => "string", "format" => "byte", "nullable" => true} = schema_30
      assert %{"type" => ["string", "null"], "format" => "byte"} = schema_31
      assert schema_31["description"] == "Base64 encoded file content"
    end

    test "non-nullable files are byte strings" do
      attr = mock_attr(:file, allow_nil?: false)

      for schema <- [TypeMapper.to_json_schema_30(attr), TypeMapper.to_json_schema_31(attr)] do
        assert %{"type" => "string", "format" => "byte"} = schema
        refute Map.has_key?(schema, "nullable")
      end
    end
  end

  describe "duration_name type mapping" do
    test "nullable durations include null in the enum as well as the type" do
      attr = mock_attr(:duration_name)
      schema_30 = TypeMapper.to_json_schema_30(attr)
      schema_31 = TypeMapper.to_json_schema_31(attr)

      assert %{"type" => "string", "nullable" => true} = schema_30
      assert schema_31["type"] == ["string", "null"]
      assert schema_30["enum"] == duration_units() ++ [nil]
      assert schema_31["enum"] == duration_units() ++ [nil]
    end

    test "non-nullable durations use exactly the units supported by Ash" do
      attr = mock_attr(:duration_name, allow_nil?: false)

      for schema <- [TypeMapper.to_json_schema_30(attr), TypeMapper.to_json_schema_31(attr)] do
        assert schema["type"] == "string"
        assert schema["enum"] == duration_units()
        refute "nanosecond" in schema["enum"]
      end
    end
  end

  describe "union type mapping" do
    test "named branches retain their titles and types" do
      attr = mock_attr({:union, [text: [type: :string], number: [type: :integer]]})

      assert_nullable_union(attr, [
        %{"title" => "text", "type" => "string"},
        %{"title" => "number", "type" => "integer"}
      ])
    end

    test "atom branches are anonymous" do
      assert_nullable_union(mock_attr({:union, [:string]}), [%{"type" => "string"}])
      attr = mock_attr({:union, [:string, :integer]})
      assert_nullable_union(attr, [%{"type" => "string"}, %{"type" => "integer"}])
    end

    test "a single named branch still accepts null" do
      attr = mock_attr({:union, [text: [type: :string]]})
      assert_nullable_union(attr, [%{"title" => "text", "type" => "string"}])
    end

    test "a nullable empty union only accepts null" do
      assert_nullable_union(mock_attr({:union, []}), [])
    end
  end

  describe "struct type mapping" do
    test "a Date exposes its fields and excludes struct metadata" do
      for nullable <- [true, false] do
        attr = mock_attr({:struct, Date}, allow_nil?: nullable)
        schema_30 = TypeMapper.to_json_schema_30(attr)
        schema_31 = TypeMapper.to_json_schema_31(attr)

        assert schema_30["type"] == "object"
        assert Map.get(schema_30, "nullable", false) == nullable
        assert schema_31["type"] == if(nullable, do: ["object", "null"], else: "object")
        assert Enum.sort(Map.keys(schema_31["properties"])) == ~w(calendar day month year)
        assert schema_30["properties"] == schema_31["properties"]
      end
    end

    test "unknown struct modules fall back to a generic object" do
      attr = mock_attr({:struct, NonExistentStruct}, allow_nil?: false)
      assert TypeMapper.to_json_schema_31(attr) == %{"type" => "object"}
      assert TypeMapper.to_json_schema_30(attr) == %{"type" => "object"}
    end

    test "a missing struct module preserves nullability" do
      attr = mock_attr({:struct, nil})
      assert TypeMapper.to_json_schema_31(attr) == %{"type" => ["object", "null"]}
      assert TypeMapper.to_json_schema_30(attr) == %{"type" => "object", "nullable" => true}
    end
  end

  describe "array of advanced types" do
    test "arrays of files preserve the item format" do
      attr = mock_attr({:array, :file}, allow_nil?: false)

      for schema <- [TypeMapper.to_json_schema_30(attr), TypeMapper.to_json_schema_31(attr)] do
        assert schema["type"] == "array"
        assert %{"type" => "string", "format" => "byte"} = schema["items"]
      end
    end

    test "a nullable array of files keeps its items non-nullable" do
      attr = mock_attr({:array, :file})
      schema_30 = TypeMapper.to_json_schema_30(attr)
      schema_31 = TypeMapper.to_json_schema_31(attr)

      assert %{"type" => "array", "nullable" => true} = schema_30
      assert schema_31["type"] == ["array", "null"]
      assert schema_30["items"]["type"] == "string"
      refute Map.has_key?(schema_30["items"], "nullable")
      assert schema_31["items"]["type"] == "string"
    end

    test "arrays of durations keep the enum on the items" do
      attr = mock_attr({:array, :duration_name}, allow_nil?: false)

      for schema <- [TypeMapper.to_json_schema_30(attr), TypeMapper.to_json_schema_31(attr)] do
        assert schema["type"] == "array"
        assert schema["items"]["enum"] == duration_units()
      end
    end
  end

  test "a nil type warns and returns an unconstrained schema" do
    attr = mock_attr(nil)

    for mapper <- [&TypeMapper.to_json_schema_30/1, &TypeMapper.to_json_schema_31/1] do
      {schema, log} = with_log(fn -> mapper.(attr) end)
      assert schema == %{}
      assert log =~ "no JSON Schema mapping for nil"
    end
  end

  describe "constraint handling for advanced types" do
    test "file type with description constraint" do
      attr = mock_attr(:file, description: "Upload your profile picture")
      schema = TypeMapper.to_json_schema_31(attr)

      assert schema["description"] == "Upload your profile picture"
    end

    test "duration_name type preserves custom description" do
      attr = mock_attr(:duration_name, description: "Time unit for billing", allow_nil?: false)
      schema = TypeMapper.to_json_schema_31(attr)

      assert schema["description"] == "Time unit for billing"
    end
  end

  defp duration_units, do: Enum.map(Ash.Type.DurationName.values(), &to_string/1)

  defp assert_nullable_union(attr, branches) do
    null_30 = %{"type" => "object", "nullable" => true, "enum" => [nil]}
    null_31 = %{"type" => "null"}
    assert TypeMapper.to_json_schema_30(attr)["anyOf"] == [null_30 | branches]
    assert TypeMapper.to_json_schema_31(attr)["anyOf"] == [null_31 | branches]
  end
end
