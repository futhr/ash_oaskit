defmodule AshOaskit.Generators.InfoBuilder do
  @moduledoc """
  Builds metadata, servers and resource tags for the generator.

  These helpers return intermediate maps. `AshOaskit.spec/1` normalizes
  the final document to string keys.
  """

  alias AshOaskit.Config

  @type opts :: keyword()

  @doc """
  Builds the Info object for the OpenAPI spec.

  ## Options

  - `:title` - API title (defaults to application config or "API")
  - `:api_version` - API version string (defaults to "1.0.0")
  - `:description` - Optional description
  - `:terms_of_service` - Optional terms of service URL
  - `:contact` - Optional contact information map
  - `:license` - Optional license information map

  ## Returns

  A map conforming to the OpenAPI Info Object specification.

  ## Examples

      iex> InfoBuilder.build_info(title: "Pet Store", api_version: "1.0.0")
      %{title: "Pet Store", version: "1.0.0"}

      iex> InfoBuilder.build_info(title: "API", description: "My API")
      %{title: "API", version: "1.0.0", description: "My API"}
  """
  @spec build_info(opts()) :: map()
  def build_info(opts) do
    info = %{
      title: Keyword.get(opts, :title, default_title()),
      version: Keyword.get(opts, :api_version, default_api_version()),
      description: Keyword.get(opts, :description),
      termsOfService: Keyword.get(opts, :terms_of_service),
      contact: Keyword.get(opts, :contact),
      license: Keyword.get(opts, :license)
    }

    Map.reject(info, fn {_, value} -> is_nil(value) end)
  end

  @doc """
  Builds servers array from options.

  Accepts either simple URL strings or full server objects with
  url, description, and variables.

  ## Options

  - `:servers` - List of server URLs or server objects

  ## Returns

  A list of server objects. Defaults to `[%{url: "/"}]` if not specified.

  ## Examples

      iex> InfoBuilder.build_servers([])
      [%{url: "/"}]

      iex> InfoBuilder.build_servers(servers: ["https://api.example.com"])
      [%{url: "https://api.example.com"}]
  """
  @spec build_servers(opts()) :: list(map())
  def build_servers(opts) do
    case Keyword.get(opts, :servers) do
      nil -> [%{url: "/"}]
      servers when is_list(servers) -> Enum.map(servers, &normalize_server/1)
    end
  end

  @doc """
  Builds tags from domain resources.

  Each resource in the domains generates a tag, which is used to
  group related operations in documentation.

  ## Parameters

  - `domains` - List of Ash domain modules

  ## Returns

  A list of tag objects with name field.

  ## Examples

      iex> InfoBuilder.build_tags([AshOaskit.Test.Blog])
      [%{name: "Post"}, %{name: "Comment"}]
  """
  @spec build_tags(list(module())) :: list(map())
  def build_tags(domains) do
    domains
    |> Enum.flat_map(&Config.domain_resources/1)
    |> build_resource_tags()
  end

  @doc """
  Returns one tag per distinct display name in the order resources appear.
  The generator passes the resources selected by `:resource_scope`.

  ## Examples

      iex> InfoBuilder.build_resource_tags([AshOaskit.Test.Post])
      [%{name: "Post"}]
  """
  @spec build_resource_tags(list(module())) :: list(map())
  def build_resource_tags(resources) do
    resources
    |> Enum.map(fn resource ->
      %{name: Config.resource_display_name(resource)}
    end)
    |> Enum.uniq_by(& &1[:name])
  end

  defp normalize_server(url) when is_binary(url), do: %{url: url}
  defp normalize_server(server) when is_map(server), do: server

  defp default_title do
    Application.get_env(:ash_oaskit, :title, "API")
  end

  defp default_api_version do
    Application.get_env(:ash_oaskit, :api_version, "1.0.0")
  end
end
