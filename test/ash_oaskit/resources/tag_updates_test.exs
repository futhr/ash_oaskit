defmodule AshOaskit.TagUpdatesTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias AshOaskit.SpecModifier
  alias AshOaskit.TagBuilder
  alias ExTLA.ModelChecker

  defmodule Updates do
    @moduledoc false

    use ExTLA.Spec

    constant(:names)
    constant(:descriptions)
    variable(:actual)
    variable(:expected)

    init do
      actual = []
      expected = []
    end

    action :write, params: [name: ^names, description: ^descriptions] do
      actual = change(actual, name, description)
      expected = replace(expected, name, description)
    end

    invariant :one_definition_in_original_position do
      actual == expected
    end

    defp change(tags, name, description) do
      spec = SpecModifier.add_tag(%{"tags" => tags}, name, description: description)
      spec["tags"]
    end

    # Linear replacement is independent of the production name index.
    defp replace(tags, name, description) do
      tag = %{"name" => name, "description" => description}

      case Enum.find_index(tags, &(&1["name"] == name)) do
        nil -> tags ++ [tag]
        position -> List.replace_at(tags, position, tag)
      end
    end
  end

  test "every edit, including repetition and restoring old metadata, preserves display order" do
    constants = %{names: MapSet.new(["Post", "post", "É"]), descriptions: MapSet.new(["a", "b"])}
    result = ModelChecker.run(Updates, %{constants: constants})

    # For 0, 1, 2 or 3 names there are 1, 6, 24 or 48 ordered documents.
    assert %{status: :ok, distinct_states: 79, transitions: 474} = result
  end

  test "batch edits keep the first position and replace the entire definition" do
    spec = %{tags: [%{name: "Post", description: "Draft"}, %{"name" => "Comment"}]}

    tags = [
      %{"name" => "Post", "description" => "Intermediate"},
      %{name: "Archive"},
      %{name: "Post", externalDocs: %{url: "https://example.test/posts"}}
    ]

    assert SpecModifier.add_tags(spec, tags) == %{
             "tags" => [
               %{"name" => "Post", "externalDocs" => %{"url" => "https://example.test/posts"}},
               %{"name" => "Comment"},
               %{"name" => "Archive"}
             ]
           }
  end

  test "a malformed or ambiguous name cannot disappear behind a later definition" do
    for invalid <- [
          %{},
          "Post",
          %{name: :post},
          %{"name" => <<255>>},
          %{:name => "Post", "name" => "Post"}
        ] do
      assert_raise ArgumentError, fn -> TagBuilder.merge_tags([invalid], [%{name: "Post"}]) end
      assert_raise ArgumentError, fn -> SpecModifier.add_tags(%{}, [invalid, %{name: "Post"}]) end
    end
  end
end
