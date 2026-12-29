defmodule AshOaskit.TagPrecedenceTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias AshOaskit.SpecModifier
  alias AshOaskit.TagBuilder

  test "the last definition wins across generated tags and overrides" do
    names = ~w(a b c d)

    for a <- names, b <- names, c <- names, d <- names, split <- 0..4 do
      tags = [
        %{name: a, description: "first"},
        %{"name" => b, "description" => "second"},
        %{name: c, description: "third"},
        %{"name" => d, "description" => "last"}
      ]

      {generated, custom} = Enum.split(tags, split)
      order = Enum.uniq([a, b, c, d])
      reversed = Enum.reverse(tags)
      winners = Enum.map(order, &last_definition(reversed, &1))
      alphabetical = Enum.map(Enum.sort(order), &last_definition(reversed, &1))

      assert TagBuilder.merge_tags(generated, custom) == alphabetical
      assert TagBuilder.merge_tags(generated, custom, :declaration) == winners
      result = SpecModifier.add_tags(%{"tags" => generated}, custom)
      assert result["tags"] === Jason.decode!(Jason.encode!(winners))
    end
  end

  defp last_definition(reversed, name) do
    Enum.find(reversed, &((&1[:name] || &1["name"]) == name))
  end
end
