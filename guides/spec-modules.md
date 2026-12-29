# Spec Modules

A spec module gives your router, tests and export task a shared definition
of the API. Define one module for each OpenAPI version you serve.

## Defining a spec module

```elixir
defmodule MyAppWeb.ApiSpec do
  use AshOaskit,
    domains: [MyApp.Blog, MyApp.Accounts],
    title: "My API",
    api_version: "1.0.0"
end
```

`use AshOaskit` implements the [Oaskit](https://hexdocs.pm/oaskit)
behaviour. Call `MyAppWeb.ApiSpec.spec()` to get the document as a map
with string keys. The first call builds it and later calls reuse it by default.

### Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `:domains` | `[module()]` | **required** | Ash domains to include |
| `:version` | `"3.0"` or `"3.1"` | `"3.1"` | OpenAPI version |
| `:title` | `String.t()` | `"API"` | `info.title` |
| `:api_version` | `String.t()` | `"1.0.0"` | `info.version` |
| `:description` | `String.t()` | `nil` | `info.description` |
| `:terms_of_service` | `String.t()` | `nil` | `info.termsOfService` |
| `:contact` | `map()` | `nil` | `info.contact` |
| `:license` | `map()` | `nil` | `info.license` |
| `:servers` | list | `[%{"url" => "/"}]` | `servers` array |
| `:security` | `[map()]` | `nil` | Top-level security requirements |
| `:external_docs` | `map()` | `nil` | External documentation object |
| `:router` | `module()` | `nil` | Phoenix router for controller introspection |
| `:modify_open_api` | function/MFA | `nil` | Post-generation hook |
| `:spec_builder` | `module()` | `nil` | `AshOaskit.SpecBuilder` implementation |
| `:cache` | `boolean()` | `true` | Cache the generated spec |
| `:resource_scope` | `:all` or `:routed` | `:all` | Use `:routed` to seed schemas/tags only from routed resources |
| `:group_by` | `:resource`, `:domain`, or `:custom` | domain configuration | Operation tag grouping |

## Serving the spec

Through the router macro (Phoenix or Plug.Router):

```elixir
use AshOaskit.Router,
  spec: MyAppWeb.ApiSpec,
  open_api: "/openapi",
  redoc3: "/redoc"
```

This serves `GET /openapi.json` (append `?pretty=1` for readable output)
and a [Redoc 3](https://redocly.com/docs/redoc) UI at `GET /redoc`.

Or wire `Oaskit.SpecController` directly:

```elixir
get "/openapi.json", Oaskit.SpecController, spec: MyAppWeb.ApiSpec
get "/redoc", Oaskit.SpecController, redoc3: "/openapi.json"
```

The `redoc:` option serves Redoc 2 instead. The two versions take different
`redoc_config` options; see the
[Redoc 3 migration guide](https://redocly.com/docs/redoc/v3.x/config-migration).
Oaskit loads the pinned Redoc 3 bundle from `https://cdn.redoc.ly` and starts it
from an inline module script, so a Content Security Policy on the route must
allow that origin and `'unsafe-inline'` in `script-src`. Oaskit disables Redoc 3
telemetry unless `redoc_config` sets `"disableTelemetry"`.

> #### Scoped routers {: .info}
>
> Redoc fetches the spec by absolute URL. If the router macro runs inside
> a `scope "/api"`, pass `redoc_spec_url: "/api/openapi.json"`.

## Customizing the generated spec

Override `modify_spec/1` to edit the document before caching. The built-in
generator passes a normalized map with string keys. A custom
`AshOaskit.SpecBuilder` can pass native keys to the callback.

Return a map. AshOaskit checks the result for ambiguous JSON keys, invalid
UTF-8 and missing local schema references. A raised exception propagates
to the caller and leaves the cache empty for that key. Call
`AshOaskit.validate/1` for full OpenAPI validation.

```elixir
defmodule MyAppWeb.ApiSpec do
  use AshOaskit, domains: [MyApp.Blog]

  @impl AshOaskit.Spec
  def modify_spec(spec) do
    spec
    |> put_in(["components", "securitySchemes"], %{
      "bearerAuth" => %{"type" => "http", "scheme" => "bearer"}
    })
    |> Map.put("security", [%{"bearerAuth" => []}])
  end
end
```

### Changing tag descriptions

A top-level tag name can occur only once in
[OpenAPI 3.0](https://spec.openapis.org/oas/v3.0.3.html#openapi-object)
and [3.1](https://spec.openapis.org/oas/v3.1.0.html#openapi-object).
To describe an existing group, replace its tag in place. The operations
keep their names and stay in the same groups.

```elixir
def modify_spec(spec) do
  AshOaskit.SpecModifier.add_tags(spec, [
    %{name: "Post", description: "Published articles"},
    %{name: "Archive", description: "Past editions"}
  ])
end
```

`add_tag/3` accepts a single name and options. `add_tags/2` handles a
list in one pass over the document. For both helpers the first appearance
sets the display position and the last definition supplies the whole tag.
Include any external docs you want to keep. Names are case-sensitive.
A callback that returns duplicate names directly raises before caching.

Use `AshOaskit.TagBuilder.merge_tags/2` when you want a separate list
sorted by name. This helper preserves the winning map's keys. The public
spec uses string keys.

## Caching in development

The default cache uses `:persistent_term`. Entries survive code reloads,
so disable caching during development to see changes immediately.

```elixir
# config/dev.exs
config :ash_oaskit, cache_specs: false
```

The switch takes effect on the next call. Use `cache: false` on a single
module to bypass the cache for that module. Neither setting clears existing
entries.

## Cache variants and concurrent calls

The cache key includes the module and the result of `cache_variant/0`.
Use a bounded set of variants because persistent terms do not expire.
Override `cache/1` to supply a backend that supports eviction. A custom
backend is responsible for handling its own failed writes.

With the Oaskit application running, concurrent requests for the same key
normally share a build. A caller that times out waiting can generate a
document independently. The same can happen when Oaskit's registry is
unavailable. Keep `modify_spec/1` safe to repeat.

## Dual-version output

The cache key does not include `:version`. Register both modules with
the router and list the default version first.

```elixir
defmodule MyAppWeb.ApiSpecV31 do
  use AshOaskit, domains: [MyApp.Blog], version: "3.1"
end

defmodule MyAppWeb.ApiSpecV30 do
  use AshOaskit, domains: [MyApp.Blog], version: "3.0"
end

use AshOaskit.Router,
  spec: [{"3.1", MyAppWeb.ApiSpecV31}, {"3.0", MyAppWeb.ApiSpecV30}],
  open_api: "/openapi"

# GET /openapi.json     -> 3.1 (first entry)
# GET /openapi/3.1.json -> 3.1
# GET /openapi/3.0.json -> 3.0
```

## Exporting the spec

```sh
mix openapi.dump MyAppWeb.ApiSpec --pretty -o priv/static/openapi.json
```

The dump task calls the spec module, including its `modify_spec/1` callback.
