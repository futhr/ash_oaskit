defmodule AshOaskit.TagBuilder do
  @moduledoc """
  Groups operations under OpenAPI tags.

  `:resource` uses the resource display name. Both `:domain` and `:custom`
  use the domain's JSON:API `open_api` tag, falling back to the last part
  of the domain module name. For example, `MyApp.Blog` yields `"Blog"`
  unless the domain sets a tag.

  `build_tags/2` sorts tags by name. When no grouping is given, it reads
  the first domain's setting and defaults to `:resource`.
  """

  alias AshOaskit.Config

  @doc """
  Builds tags for the OpenAPI specification.

  ## Options

  - `:group_by` - Grouping strategy: `:resource`, `:domain`, or `:custom`.
    Defaults to checking domain configuration, then `:resource`.
  - `:include_descriptions` - Whether to include tag descriptions. Defaults to true.

  ## Examples

      iex> AshOaskit.TagBuilder.build_tags([AshOaskit.Test.Blog], group_by: :resource)
      [
        %{name: "Comment", description: "Operations on Comment resources"},
        %{name: "Post", description: "Operations on Post resources"}
      ]

      iex> AshOaskit.TagBuilder.build_tags([AshOaskit.Test.Blog, AshOaskit.Test.Publishing],
      ...>   group_by: :domain
      ...> )
      [
        %{name: "Blog", description: "Blog domain operations"},
        %{name: "Publishing", description: "Publishing domain operations"}
      ]
  """
  @spec build_tags(list(module()), keyword()) :: list(map())
  def build_tags(domains, opts \\ []) do
    group_by = Keyword.get(opts, :group_by) || get_default_grouping(domains)
    include_descriptions = Keyword.get(opts, :include_descriptions, true)

    case group_by do
      :domain -> build_domain_tags(domains, include_descriptions)
      :custom -> build_custom_tags(domains, include_descriptions)
      _ -> build_resource_tags(domains, include_descriptions)
    end
  end

  @doc """
  Builds tags based on resources (default grouping).

  Each resource becomes a tag.

  ## Examples

      iex> AshOaskit.TagBuilder.build_resource_tags([AshOaskit.Test.Blog], false)
      [%{name: "Comment"}, %{name: "Post"}]
  """
  @spec build_resource_tags(list(module()), boolean()) :: list(map())
  def build_resource_tags(domains, include_descriptions \\ true) do
    domains
    |> Enum.flat_map(&Config.domain_resources/1)
    |> Enum.map(fn resource ->
      name = resource_tag_name(resource)
      build_tag(name, resource_description(name, include_descriptions))
    end)
    |> Enum.uniq_by(& &1[:name])
    |> Enum.sort_by(& &1[:name])
  end

  @doc """
  Builds tags based on domains.

  Each domain becomes a tag, and all resources in that domain share the tag.

  ## Examples

      iex> AshOaskit.TagBuilder.build_domain_tags([AshOaskit.Test.Blog, AshOaskit.Test.Publishing])
      [
        %{name: "Blog", description: "Blog domain operations"},
        %{name: "Publishing", description: "Publishing domain operations"}
      ]
  """
  @spec build_domain_tags(list(module()), boolean()) :: list(map())
  def build_domain_tags(domains, include_descriptions \\ true) do
    domains
    |> Enum.map(fn domain ->
      name = domain_tag_name(domain)
      build_tag(name, domain_description(name, include_descriptions))
    end)
    |> Enum.uniq_by(& &1[:name])
    |> Enum.sort_by(& &1[:name])
  end

  @doc """
  Builds tags for `:custom` grouping using the same domain overrides as `build_domain_tags/2`.
  """
  @spec build_custom_tags(list(module()), boolean()) :: list(map())
  def build_custom_tags(domains, include_descriptions \\ true) do
    build_domain_tags(domains, include_descriptions)
  end

  @doc """
  Gets the tag name for an operation based on the route.

  ## Options

  - `:group_by` - Grouping strategy: `:resource`, `:domain` or `:custom`. Defaults to `:resource`.

  ## Examples

      iex> route = %{resource: AshOaskit.Test.Post}
      ...> AshOaskit.TagBuilder.operation_tag(route, group_by: :resource)
      "Post"

      iex> route = %{resource: AshOaskit.Test.Post, domain: AshOaskit.Test.Blog}
      ...> AshOaskit.TagBuilder.operation_tag(route, group_by: :domain)
      "Blog"
  """
  @spec operation_tag(map(), keyword()) :: String.t() | nil
  def operation_tag(route, opts \\ []) do
    group_by = Keyword.get(opts, :group_by, :resource)
    resource = Map.get(route, :resource)
    domain = Map.get(route, :domain)

    case group_by do
      grouping when grouping in [:domain, :custom] ->
        if domain, do: domain_tag_name(domain), else: get_resource_domain_tag(resource)

      _ ->
        resource_tag_name(resource)
    end
  end

  @doc """
  Gets tags for an operation (returns as a list for OpenAPI operation tags).

  ## Examples

      iex> route = %{resource: AshOaskit.Test.Post}
      ...> AshOaskit.TagBuilder.operation_tags(route)
      ["Post"]
  """
  @spec operation_tags(map(), keyword()) :: list(String.t() | nil)
  def operation_tags(route, opts \\ []) do
    [operation_tag(route, opts)]
  end

  @doc """
  Builds a tag object with optional description and external docs.

  ## Options

  - `:external_docs` - External documentation URL and description.

  ## Examples

      iex> AshOaskit.TagBuilder.build_tag("Posts", "Operations for blog posts")
      %{name: "Posts", description: "Operations for blog posts"}

      iex> AshOaskit.TagBuilder.build_tag("Posts", nil,
      ...>   external_docs: %{url: "https://docs.example.com"}
      ...> )
      %{name: "Posts", externalDocs: %{url: "https://docs.example.com"}}
  """
  @spec build_tag(String.t(), String.t() | nil, keyword()) :: map()
  def build_tag(name, description \\ nil, opts \\ []) do
    external_docs = Keyword.get(opts, :external_docs)

    tag = %{name: name}
    tag = if description, do: Map.put(tag, :description, description), else: tag
    tag = if external_docs, do: Map.put(tag, :externalDocs, external_docs), else: tag
    tag
  end

  @doc """
  Gets the default grouping strategy for the given domains.

  Checks the first domain's configuration for `group_by` setting.
  Defaults to `:resource`.

  ## Examples

      iex> AshOaskit.TagBuilder.get_default_grouping([AshOaskit.Test.Blog])
      :resource
  """
  @spec get_default_grouping(list(module())) :: atom()
  def get_default_grouping([]), do: :resource

  def get_default_grouping([domain | _]) do
    Config.group_by(domain) || :resource
  end

  @doc """
  Returns the resource display name, using its JSON:API type when available.

  ## Examples

      iex> AshOaskit.TagBuilder.resource_tag_name(AshOaskit.Test.Post)
      "Post"
  """
  @spec resource_tag_name(module() | nil) :: String.t() | nil
  def resource_tag_name(nil), do: nil

  def resource_tag_name(resource) when is_atom(resource) do
    Config.resource_display_name(resource)
  end

  @doc """
  Extracts the tag name from a domain module.

  ## Examples

      iex> AshOaskit.TagBuilder.domain_tag_name(AshOaskit.Test.Blog)
      "Blog"
  """
  @spec domain_tag_name(module()) :: String.t()
  def domain_tag_name(domain) when is_atom(domain) do
    Config.domain_tag(domain) ||
      domain
      |> Module.split()
      |> List.last()
  end

  @doc """
  Merges two lists of tags. Later definitions replace earlier ones in full.

  Names are case-sensitive UTF-8 strings under `:name` or `"name"`. The last
  custom definition wins over any generated definition. The default order
  is alphabetical. Pass `:declaration` to keep each name's first position.

      iex> generated = [%{name: "Posts"}, %{name: "Comments"}]
      ...> custom = [%{name: "Posts", description: "Custom description"}]
      ...> AshOaskit.TagBuilder.merge_tags(generated, custom)
      [%{name: "Comments"}, %{name: "Posts", description: "Custom description"}]
  """
  @spec merge_tags([map()], [map()], :name | :declaration) :: [map()]
  def merge_tags(generated, custom, order \\ :name) do
    initial = Enum.reduce(generated, {[], %{}}, &index_tag/2)
    {names, tags} = Enum.reduce(custom, initial, &index_tag/2)

    ordered =
      case order do
        :name -> Enum.sort(names)
        :declaration -> Enum.reverse(names)
      end

    Enum.map(ordered, &Map.fetch!(tags, &1))
  end

  defp index_tag(tag, {names, tags}) do
    case tag_name(tag) do
      {:ok, name} ->
        names = if Map.has_key?(tags, name), do: names, else: [name | names]
        {names, Map.put(tags, name, tag)}

      {:error, error} ->
        raise error
    end
  end

  @doc """
  Checks the names of top-level tags in a finished document.

  Operations may refer to a name that has no top-level declaration.
  """
  @spec validate_names(term()) :: :ok | {:error, Exception.t()}
  def validate_names(tags) when is_list(tags) do
    case Enum.reduce_while(tags, MapSet.new(), &check_name/2) do
      %MapSet{} -> :ok
      error -> error
    end
  end

  def validate_names(_), do: {:error, ArgumentError.exception("OpenAPI tags must be a list")}

  defp check_name(tag, seen) do
    case tag_name(tag) do
      {:ok, name} ->
        if MapSet.member?(seen, name) do
          {:halt, {:error, ArgumentError.exception("duplicate OpenAPI tag #{inspect(name)}")}}
        else
          {:cont, MapSet.put(seen, name)}
        end

      error ->
        {:halt, error}
    end
  end

  defp tag_name(%{:name => _, "name" => _}),
    do: {:error, ArgumentError.exception("ambiguous OpenAPI tag name")}

  defp tag_name(%{name: name}), do: check_string(name)
  defp tag_name(%{"name" => name}), do: check_string(name)
  defp tag_name(_), do: check_string(nil)

  defp check_string(name) do
    if is_binary(name) and String.valid?(name),
      do: {:ok, name},
      else: {:error, ArgumentError.exception("OpenAPI tag name must be a UTF-8 string")}
  end

  @doc """
  Builds tags with external documentation links.

  ## Options

  - `:base_url` - Base URL for external documentation.
  - `:group_by` - Grouping strategy.

  ## Examples

      iex> [tag] =
      ...>   AshOaskit.TagBuilder.build_tags_with_docs([AshOaskit.Test.Blog],
      ...>     group_by: :domain,
      ...>     base_url: "https://docs.example.com"
      ...>   )
      ...>
      ...> tag.externalDocs.url
      "https://docs.example.com/blog"
  """
  @spec build_tags_with_docs(list(module()), keyword()) :: list(map())
  def build_tags_with_docs(domains, opts \\ []) do
    base_url = Keyword.get(opts, :base_url)
    group_by = Keyword.get(opts, :group_by) || get_default_grouping(domains)

    tags = build_tags(domains, Keyword.put(opts, :group_by, group_by))

    if base_url do
      Enum.map(tags, fn tag ->
        slug = tag[:name] |> String.downcase() |> String.replace(" ", "-")
        external_docs = %{url: "#{base_url}/#{slug}"}
        Map.put(tag, :externalDocs, external_docs)
      end)
    else
      tags
    end
  end

  @spec resource_description(String.t(), boolean()) :: String.t() | nil
  defp resource_description(_, false), do: nil
  defp resource_description(name, true), do: "Operations on #{name} resources"

  @spec domain_description(String.t(), boolean()) :: String.t() | nil
  defp domain_description(_, false), do: nil
  defp domain_description(name, true), do: "#{name} domain operations"

  @spec get_resource_domain_tag(module()) :: String.t()
  defp get_resource_domain_tag(resource) do
    case Ash.Resource.Info.domain(resource) do
      nil -> resource_tag_name(resource)
      domain -> domain_tag_name(domain)
    end
  end
end
