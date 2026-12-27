defmodule AshOaskit.TagBuilderTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias AshOaskit.TagBuilder
  alias AshOaskit.Test.Blog
  alias AshOaskit.Test.Publishing

  defmodule Reports do
    @moduledoc false
    use Ash.Domain, validate_config_inclusion?: false, extensions: [AshJsonApi.Domain]

    json_api do
      open_api do
        tag "Sales Reports"
        group_by :domain
      end
    end
  end

  doctest TagBuilder

  describe "build_tag/3" do
    test "builds tag with name only" do
      tag = TagBuilder.build_tag("Posts")

      assert tag == %{name: "Posts"}
    end

    test "builds tag with name and description" do
      tag = TagBuilder.build_tag("Posts", "Blog post operations")

      assert tag == %{name: "Posts", description: "Blog post operations"}
    end

    test "builds tag with external docs" do
      external_docs = %{url: "https://docs.example.com/posts"}
      tag = TagBuilder.build_tag("Posts", nil, external_docs: external_docs)

      assert tag == %{name: "Posts", externalDocs: external_docs}
    end

    test "builds tag with all fields" do
      external_docs = %{url: "https://docs.example.com/posts", description: "Full docs"}
      tag = TagBuilder.build_tag("Posts", "Blog posts", external_docs: external_docs)

      assert tag[:name] == "Posts"
      assert tag[:description] == "Blog posts"
      assert tag[:externalDocs] == external_docs
    end

    test "ignores nil description" do
      tag = TagBuilder.build_tag("Posts", nil)

      assert tag == %{name: "Posts"}
      refute Map.has_key?(tag, :description)
    end
  end

  describe "resource_tag_name/1" do
    test "extracts last module segment" do
      assert TagBuilder.resource_tag_name(MyApp.Blog.Post) == "Post"
      assert TagBuilder.resource_tag_name(MyApp.Blog.Comment) == "Comment"
    end

    test "handles single segment modules" do
      assert TagBuilder.resource_tag_name(Post) == "Post"
    end

    test "handles deeply nested modules" do
      assert TagBuilder.resource_tag_name(MyApp.V1.Blog.Resources.Post) == "Post"
    end
  end

  describe "domain_tag_name/1" do
    test "extracts last module segment" do
      assert TagBuilder.domain_tag_name(Blog) == "Blog"
      assert TagBuilder.domain_tag_name(Publishing) == "Publishing"
    end

    test "handles deeply nested modules" do
      assert TagBuilder.domain_tag_name(AshOaskit.Test.SimpleDomain) == "SimpleDomain"
    end
  end

  describe "operation_tag/2" do
    test "returns resource name by default" do
      route = %{resource: MyApp.Blog.Post}

      assert TagBuilder.operation_tag(route) == "Post"
    end

    test "returns resource name for :resource grouping" do
      route = %{resource: MyApp.Blog.Post}

      assert TagBuilder.operation_tag(route, group_by: :resource) == "Post"
    end

    test "handles missing resource gracefully" do
      route = %{}

      assert TagBuilder.operation_tag(route) == nil
    end
  end

  describe "operation_tags/2" do
    test "returns list with single tag" do
      route = %{resource: MyApp.Blog.Post}

      tags = TagBuilder.operation_tags(route)

      assert tags == ["Post"]
    end

    test "uses the configured tag of the route domain" do
      route = %{domain: Reports, resource: AshOaskit.Test.Post}

      for grouping <- [:domain, :custom] do
        assert TagBuilder.operation_tags(route, group_by: grouping) == ["Sales Reports"]
      end
    end
  end

  describe "build_resource_tags/2" do
    test "returns empty list for empty domains" do
      assert TagBuilder.build_resource_tags([]) == []
    end

    test "sorts and deduplicates resources shared by domains" do
      assert TagBuilder.build_resource_tags([Blog, AshOaskit.Test.SimpleDomain]) == [
               %{name: "Comment", description: "Operations on Comment resources"},
               %{name: "Post", description: "Operations on Post resources"}
             ]
    end

    test "omits descriptions when requested" do
      assert TagBuilder.build_resource_tags([Blog], false) == [
               %{name: "Comment"},
               %{name: "Post"}
             ]
    end
  end

  describe "build_domain_tags/2" do
    test "returns empty list for empty domains" do
      tags = TagBuilder.build_domain_tags([])

      assert tags == []
    end

    test "sorts unique tags by their configured name" do
      assert TagBuilder.build_domain_tags([Reports, Blog, Reports, Publishing], false) == [
               %{name: "Blog"},
               %{name: "Publishing"},
               %{name: "Sales Reports"}
             ]
    end
  end

  describe "build_custom_tags/2" do
    test "returns empty list for empty domains" do
      assert TagBuilder.build_custom_tags([]) == []
    end

    test "uses the configured name or falls back to the domain name" do
      assert TagBuilder.build_custom_tags([Reports, Blog], false) == [
               %{name: "Blog"},
               %{name: "Sales Reports"}
             ]
    end
  end

  describe "build_tags/2" do
    test "defaults to resources unless the first domain sets a grouping" do
      assert TagBuilder.build_tags([Blog], include_descriptions: false) == [
               %{name: "Comment"},
               %{name: "Post"}
             ]

      assert TagBuilder.build_tags([Reports, Blog], include_descriptions: false) == [
               %{name: "Blog"},
               %{name: "Sales Reports"}
             ]
    end

    test "explicit resource grouping overrides the domain setting" do
      assert TagBuilder.build_tags([Reports, Blog],
               group_by: :resource,
               include_descriptions: false
             ) ==
               [%{name: "Comment"}, %{name: "Post"}]
    end

    test "domain and custom descriptions use the resolved name" do
      for grouping <- [:domain, :custom] do
        assert TagBuilder.build_tags([Reports, Blog], group_by: grouping) == [
                 %{name: "Blog", description: "Blog domain operations"},
                 %{name: "Sales Reports", description: "Sales Reports domain operations"}
               ]

        assert TagBuilder.build_tags([Reports], group_by: grouping, include_descriptions: false) ==
                 [%{name: "Sales Reports"}]
      end
    end
  end

  describe "get_default_grouping/1" do
    test "returns :resource for empty list" do
      assert TagBuilder.get_default_grouping([]) == :resource
    end

    test "returns :resource as default" do
      # Without AshJsonApi config, should default to :resource
      assert TagBuilder.get_default_grouping([Blog]) == :resource
    end
  end

  describe "merge_tags/2" do
    test "returns generated tags when no custom tags" do
      generated = [%{name: "Posts"}, %{name: "Comments"}]

      result = TagBuilder.merge_tags(generated, [])

      # merge_tags sorts results alphabetically
      assert result == [%{name: "Comments"}, %{name: "Posts"}]
    end

    test "returns custom tags when no generated tags" do
      custom = [%{name: "Custom"}]

      result = TagBuilder.merge_tags([], custom)

      assert result == custom
    end

    test "custom tags override generated with same name" do
      generated = [%{name: "Posts", description: "Generated"}]
      custom = [%{name: "Posts", description: "Custom"}]

      result = TagBuilder.merge_tags(generated, custom)

      assert [_] = result
      assert hd(result)[:description] == "Custom"
    end

    test "adds custom tags not in generated" do
      generated = [%{name: "Posts"}]
      custom = [%{name: "Custom"}]

      result = TagBuilder.merge_tags(generated, custom)

      assert [_, _] = result
      tag_names = Enum.map(result, & &1[:name])
      assert "Posts" in tag_names
      assert "Custom" in tag_names
    end

    test "keeps every name once" do
      generated = [%{name: "Posts"}, %{name: "Posts", description: "Again"}]

      custom = [
        %{name: "Users"},
        %{name: "Users", description: "Last"},
        %{"name" => "Posts", "description" => "Custom"}
      ]

      assert TagBuilder.merge_tags(generated, custom) == [
               %{"name" => "Posts", "description" => "Custom"},
               %{name: "Users", description: "Last"}
             ]
    end

    test "sorts merged tags alphabetically" do
      generated = [%{name: "Zebra"}]
      custom = [%{name: "Alpha"}]

      result = TagBuilder.merge_tags(generated, custom)

      tag_names = Enum.map(result, & &1[:name])
      assert tag_names == ["Alpha", "Zebra"]
    end

    test "handles complex merge scenario" do
      generated = [
        %{name: "Posts", description: "Generated posts"},
        %{name: "Comments", description: "Generated comments"}
      ]

      custom = [
        %{
          name: "Posts",
          description: "Custom posts",
          externalDocs: %{url: "..."}
        },
        %{name: "NewTag", description: "Brand new"}
      ]

      result = TagBuilder.merge_tags(generated, custom)

      assert [_, _, _] = result

      posts_tag = Enum.find(result, &(&1[:name] == "Posts"))
      assert posts_tag[:description] == "Custom posts"
      assert Map.has_key?(posts_tag, :externalDocs)

      comments_tag = Enum.find(result, &(&1[:name] == "Comments"))
      assert comments_tag[:description] == "Generated comments"

      new_tag = Enum.find(result, &(&1[:name] == "NewTag"))
      assert new_tag[:description] == "Brand new"
    end
  end

  describe "build_tags_with_docs/2" do
    test "builds a lowercase slug from a configured tag with spaces" do
      assert [
               %{
                 name: "Sales Reports",
                 externalDocs: %{url: "https://docs.example.com/sales-reports"}
               }
             ] =
               TagBuilder.build_tags_with_docs([Reports], base_url: "https://docs.example.com")
    end

    test "omits external docs without a base URL" do
      assert TagBuilder.build_tags_with_docs([Blog], group_by: :domain) ==
               [%{name: "Blog", description: "Blog domain operations"}]
    end
  end

  describe "schema structure validation" do
    test "all tags are valid OpenAPI tag objects" do
      tags = [
        TagBuilder.build_tag("Posts"),
        TagBuilder.build_tag("Posts", "Description"),
        TagBuilder.build_tag("Posts", "Description", external_docs: %{url: "https://example.com"})
      ]

      for tag <- tags do
        assert is_map(tag)
        assert is_binary(tag[:name])
        if Map.has_key?(tag, :description), do: assert(is_binary(tag[:description]))
        if Map.has_key?(tag, :externalDocs), do: assert(is_map(tag[:externalDocs]))
      end
    end

    test "tags can be serialized to JSON" do
      tags = [
        TagBuilder.build_tag("Posts", "Blog posts"),
        TagBuilder.build_tag("Comments", nil, external_docs: %{url: "https://docs.example.com"})
      ]

      assert {:ok, _} = Jason.encode(tags)
    end
  end

  describe "with real Ash domains" do
    test "adds a documentation URL to every resource tag" do
      tags =
        TagBuilder.build_tags_with_docs([Publishing], base_url: "https://api.example.com/docs")

      assert Enum.map(tags, & &1.name) == ~w(Article ArticleTag Author Category Review Tag)

      for tag <- tags do
        assert tag.externalDocs.url == "https://api.example.com/docs/#{String.downcase(tag.name)}"
      end
    end

    test "resolves the domain from the resource when the route has no domain" do
      for grouping <- [:domain, :custom] do
        assert TagBuilder.operation_tag(%{resource: AshOaskit.Test.Article}, group_by: grouping) ==
                 "Publishing"
      end
    end

    test "get_default_grouping with real domain" do
      result = TagBuilder.get_default_grouping([Publishing])

      assert result == :resource
    end
  end

  describe "integration scenarios" do
    test "building tags for multi-domain API" do
      domains = [Blog, Publishing, AshOaskit.Test.SimpleDomain]

      domain_tags = TagBuilder.build_tags(domains, group_by: :domain)

      assert length(domain_tags) == 3
      tag_names = Enum.map(domain_tags, & &1[:name])
      assert "Blog" in tag_names
      assert "Publishing" in tag_names
      assert "SimpleDomain" in tag_names
    end

    test "merging generated and custom tags for documentation" do
      generated =
        TagBuilder.build_domain_tags([Blog, Publishing], true)

      custom = [
        %{
          name: "Blog",
          description: "Custom blog description with more detail",
          externalDocs: %{
            url: "https://docs.example.com/blog",
            description: "Complete blog API documentation"
          }
        },
        %{
          name: "Webhooks",
          description: "Webhook configuration endpoints"
        }
      ]

      merged = TagBuilder.merge_tags(generated, custom)

      assert length(merged) == 3

      blog = Enum.find(merged, &(&1[:name] == "Blog"))
      assert blog[:description] == "Custom blog description with more detail"
      assert Map.has_key?(blog, :externalDocs)
    end
  end

  describe "edge cases" do
    test "resolves the domain of a resource with a different JSON:API type" do
      route = %{resource: AshOaskit.Test.NoTypeResource}
      assert TagBuilder.operation_tag(route, group_by: :domain) == "EdgeCaseDomain"
    end

    test "resource_tag_name returns nil for nil" do
      assert TagBuilder.resource_tag_name(nil) == nil
    end
  end

  describe "get_resource_domain_tag with nil domain" do
    test "operation_tag with :domain grouping falls back to resource name when domain is nil" do
      route = %{resource: AshOaskit.Test.NoDomainResource}

      tag = TagBuilder.operation_tag(route, group_by: :domain)

      assert tag == "NoDomainResource"
    end

    test "operation_tags returns list with fallback tag when domain is nil" do
      route = %{resource: AshOaskit.Test.NoDomainResource}

      tags = TagBuilder.operation_tags(route, group_by: :domain)

      assert tags == ["NoDomainResource"]
    end
  end
end
