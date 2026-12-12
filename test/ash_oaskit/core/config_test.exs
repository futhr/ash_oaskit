defmodule AshOaskit.ConfigTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias AshOaskit.Config
  alias AshOaskit.Test.Blog
  alias AshOaskit.Test.Comment
  alias AshOaskit.Test.EdgeCaseDomain
  alias AshOaskit.Test.Kennel
  alias AshOaskit.Test.MappedFieldResource
  alias AshOaskit.Test.Nested
  alias AshOaskit.Test.NilTypeResource
  alias AshOaskit.Test.NoDomainResource
  alias AshOaskit.Test.NoTypeResource
  alias AshOaskit.Test.Post
  alias AshOaskit.Test.Scoped
  alias AshOaskit.Test.SimpleDomain

  describe "resource names" do
    test "uses the declared JSON:API type and camelizes it for display" do
      assert Config.resource_type(Post) == "post"
      assert Config.resource_type(Comment) == "comment"
      assert Config.resource_type(NoTypeResource) == "no-type-resource"
      assert Config.resource_type(Nested.State) == "reconciliation-state"
      assert Config.resource_display_name(Post) == "Post"
      assert Config.resource_display_name(Nested.State) == "ReconciliationState"
    end

    test "falls back to the last module segment without a configured type" do
      assert Config.resource_type(NilTypeResource) == "nil_type_resource"
      assert Config.resource_type(NoDomainResource) == "no_domain_resource"
      assert Config.resource_display_name(NoDomainResource) == "NoDomainResource"
      assert Config.resource_display_name(MyApp.Blog.Post) == "Post"
    end

    test "applies field and argument mappings and respects hidden fields" do
      assert Config.json_field_name(MappedFieldResource, :first_name) == "firstName"
      assert Config.json_argument_name(MappedFieldResource, :create, :editor_note) == "editorNote"
      assert Config.show_field?(MappedFieldResource, :first_name)
      refute Config.show_field?(MappedFieldResource, :internal_score)
    end

    test "plain Ash resources keep field and argument names unchanged" do
      assert Config.json_field_name(NoDomainResource, :display_name) == "display_name"

      assert Config.json_argument_name(NoDomainResource, :create, :force_refresh) ==
               "force_refresh"

      assert Config.show_field?(NoDomainResource, :internal_score)
    end
  end

  describe "resource options" do
    test "filter and sort derivation default to true and can be disabled independently" do
      for resource <- [Post, Comment, NoDomainResource] do
        assert Config.derive_filter?(resource) == true
        assert Config.derive_sort?(resource) == true
      end

      assert Config.derive_filter?(Kennel.Owner) == false
      assert Config.derive_sort?(Kennel.Owner) == true
    end

    test "distinguishes an empty include list from a resource without AshJsonApi" do
      assert Config.includes(Scoped.Device) == [:site]
      assert Config.includes(Post) == []
      assert Config.includes(NoDomainResource) == nil
      assert Config.default_fields(Post) == nil
      assert Config.default_fields(NoDomainResource) == nil
    end
  end

  describe "domains" do
    test "reads the resource list independently of route configuration" do
      for domain <- [Blog, SimpleDomain] do
        assert Enum.sort(Config.domain_resources(domain)) == [Comment, Post]
        assert Config.domain_tag(domain) == nil
        assert Config.group_by(domain) == nil
        assert Config.route_prefix(domain) == ""
      end

      assert Config.route_prefix(EdgeCaseDomain) == "/edge"
      assert Config.domain_routes(SimpleDomain) == []
    end

    test "keeps route types, resource bindings and actions" do
      routes = Enum.map(Config.domain_routes(Blog), &{&1.type, &1.route, &1.resource, &1.action})

      assert {:index, "/posts", Post, :read} in routes
      assert {:get, "/posts/:id", Post, :read} in routes
      assert {:patch, "/posts/:id", Post, :update} in routes
      assert {:post, "/comments", Comment, :create} in routes
    end
  end

  describe "resource metadata" do
    test "returns actions defined on the requested resource" do
      assert names(Config.resource_actions(Post)) == [:create, :destroy, :read, :update]
      assert names(Config.resource_actions(Comment)) == [:create, :destroy, :read]
      assert %{name: :read, type: :read} = Config.resource_action(Post, :read)
      assert %{name: :create, type: :create} = Config.resource_action(Post, :create)
      assert Config.resource_action(Comment, :update) == nil
    end

    test "public attributes include primary keys and exclude private attributes" do
      assert %{public?: false} = Ash.Resource.Info.attribute(Post, :internal_notes)

      for resource <- [Post, Comment] do
        assert Config.primary_key(resource) == [:id]
        attributes = Config.public_attributes(resource)
        assert :id in names(attributes)
        assert Enum.all?(attributes, & &1.public?)
      end

      public = names(Config.public_attributes(Post))
      assert :title in public
      refute :internal_notes in public
    end

    test "looks up the relationship and its destination by name" do
      assert [%{name: :site, destination: Scoped.Site} = site] =
               Config.relationships(Scoped.Device)

      assert Config.relationship(Scoped.Device, :site) == site
      assert Config.relationships(Post) == []
      assert Config.relationships(Comment) == []
      assert Config.relationship(Post, :author) == nil
    end
  end

  defp names(items), do: Enum.sort(Enum.map(items, & &1.name))
end
