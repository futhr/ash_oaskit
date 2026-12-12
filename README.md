# AshOaskit

[![Hex.pm](https://img.shields.io/hexpm/v/ash_oaskit.svg)](https://hex.pm/packages/ash_oaskit)
[![Docs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/ash_oaskit)
[![CI](https://github.com/futhr/ash_oaskit/actions/workflows/ci.yml/badge.svg)](https://github.com/futhr/ash_oaskit/actions/workflows/ci.yml)
[![Coverage](https://codecov.io/gh/futhr/ash_oaskit/branch/main/graph/badge.svg)](https://codecov.io/gh/futhr/ash_oaskit)
[![License](https://img.shields.io/github/license/futhr/ash_oaskit.svg)](LICENSE.md)

AshOaskit generates OpenAPI 3.0 and 3.1 documents from [Ash](https://ash-hq.org/)
domains. It derives schemas from your resources and paths from
[AshJsonApi](https://hexdocs.pm/ash_json_api) routes. You can also include
documented Phoenix controllers.

[Installation](#installation) |
[Quick Start](#quick-start) |
[Livebooks](#try-it-interactively) |
[Configuration](#configuration) |
[API Reference](#api-reference) |
[Router Integration](#router-integration)

## Installation

Add the Hex dependency to `mix.exs`.

```elixir
{:ash_oaskit, "~> 0.5.0"}
```

Keep `:ash_json_api` in your application if you use JSON:API routes.
Phoenix and Igniter are optional. For YAML export, add `{:ymlr, "~> 5.0"}`.

See [Hex](https://hex.pm/packages/ash_oaskit/0.5.0) for the dependencies of
v0.5.0 and [mix.exs](https://github.com/futhr/ash_oaskit/blob/main/mix.exs)
for the requirements on the main branch.

Set Ash's string length policy in your application's `config/config.exs`.
Counting code points matches JSON Schema's string length constraints.

```elixir
config :ash, default_string_length_count: :codepoints
```

## Quick Start

### Define a Spec Module

For an application with a `MyApp.Blog` domain, define a module that
your router and export task can share.

```elixir
defmodule MyAppWeb.ApiSpec do
  use AshOaskit,
    domains: [MyApp.Blog],
    title: "My API",
    api_version: "1.0.0"
end
```

In your Phoenix or Plug router, mount the JSON document at
`/openapi.json` and the [Redoc](https://redocly.com/redoc) UI at `/redoc`.

```elixir
use AshOaskit.Router,
  spec: MyAppWeb.ApiSpec,
  open_api: "/openapi",
  redoc3: "/redoc"
```

`MyAppWeb.ApiSpec.spec()` returns the document as a map with string keys.
By default the module caches it in `:persistent_term`. The
[Spec Modules guide](guides/spec-modules.md) covers customization, cache
variants and serving both versions from one router.

> #### Development {: .tip}
>
> Add `config :ash_oaskit, cache_specs: false` to `config/dev.exs` so
> code reloads regenerate the spec.

### Generate a Spec Programmatically

Use `AshOaskit.spec/1` to build a fresh document. `:version` selects the
OpenAPI format and `:api_version` sets the version of your API in `info.version`.

```elixir
spec = AshOaskit.spec(domains: [MyApp.Blog], version: "3.1", api_version: "2.0.0")
spec["openapi"]         # "3.1.0"
spec["info"]["version"] # "2.0.0"

legacy = AshOaskit.spec_30(domains: [MyApp.Blog])
legacy["openapi"]       # "3.0.3"
```

Both formats describe the same routes. For a nullable string, OpenAPI 3.0
uses `nullable: true` and 3.1 uses `type: ["string", "null"]`. The enclosing
schema's `required` list controls whether the field may be omitted.

### CLI Generation

```bash
# Export the document served by the spec module
mix openapi.dump MyAppWeb.ApiSpec --pretty -o openapi.json

# Generate without a spec module
mix ash_oaskit.generate -d MyApp.Blog -o openapi.json

# Generate OpenAPI 3.0 spec
mix ash_oaskit.generate -d MyApp.Blog -v 3.0 -o openapi-3.0.json

# Generate YAML format (requires ymlr)
mix ash_oaskit.generate -d MyApp.Blog -f yaml -o openapi.yaml
```

### Field Visibility

Response schemas use public fields and respect JSON:API field names
and visibility settings. Request bodies follow the routed action's
accepted attributes and public arguments.

```elixir
attributes do
  uuid_primary_key :id

  attribute :title, :string do
    public? true
  end

  # Private by default
  attribute :internal_notes, :string
end
```

## Configuration

### Application Config

```elixir
config :ash_oaskit,
  version: "3.1",           # Default OpenAPI version
  title: "My API",          # Default API title
  api_version: "1.0.0"      # Default API version
```

### Spec Options

| Option | Type | Description |
|--------|------|-------------|
| `:domains` | `[module()]` | **Required.** Ash domains to include |
| `:version` | `String.t()` | OpenAPI version: `"3.0"` or `"3.1"` |
| `:title` | `String.t()` | API title for info section |
| `:api_version` | `String.t()` | API version string |
| `:description` | `String.t()` | API description |
| `:servers` | list | Server URLs or server objects |
| `:contact` | `map()` | Contact information |
| `:license` | `map()` | License information |
| `:terms_of_service` | `String.t()` | Terms of service URL |
| `:security` | `[map()]` | Security requirements |
| `:group_by` | `:resource`, `:domain` or `:custom` | How to group operations under tags |
| `:resource_scope` | `:all` or `:routed` | Which resources contribute schemas and resource tags |

With `:routed`, generation starts with resources that have JSON:API routes.
The schema builder still follows relationships and embedded resources to
include referenced schemas. A domain without routes can produce an empty
`paths` map even when `:all` includes its resource schemas.

## API Reference

### Core Functions

```elixir
# Generate spec with options
AshOaskit.spec(domains: [Domain], title: "API", api_version: "1.0")

# Version-specific shortcuts
AshOaskit.spec_30(domains: [Domain])  # Force 3.0
AshOaskit.spec_31(domains: [Domain])  # Force 3.1
```

### Spec Validation

Generation checks local schema references. Use [Oaskit](https://hexdocs.pm/oaskit)
through `AshOaskit.validate/1` to validate the entire document.

```elixir
spec = AshOaskit.spec(domains: [MyApp.Blog])

# Returns {:ok, %Oaskit.Spec.OpenAPI{}} or {:error, reason}
{:ok, validated} = AshOaskit.validate(spec)

# Raises on invalid specs
validated = AshOaskit.validate!(spec)
```

### Type Mapping

Literal defaults are included only for non-sensitive fields and action
arguments. Values marked `sensitive? true` are omitted from defaults in both
OpenAPI versions, while their types and constraints remain documented. Runtime
default callbacks are never executed during generation.

| Ash Type | JSON Schema | Format |
|----------|-------------|--------|
| `:string`, `:ci_string`, `:atom`, `:module` | `string` | - |
| `:integer` | `integer` | - |
| `:float` | `number` | `float` |
| `:decimal` | `string` | exact decimal pattern |
| `:boolean` | `boolean` | - |
| `:date` | `string` | `date` |
| `:time`, `:time_usec` | `string` | `time-local` with local ISO 8601 pattern |
| `:datetime`, `:utc_datetime`, `:utc_datetime_usec` | `string` | `date-time` |
| `:naive_datetime` | `string` | `date-time-local` with local ISO 8601 pattern |
| `:duration` | `string` | `duration` |
| `:uuid`, `:uuid_v7` | `string` | `uuid` |
| `:binary` | `string` | `binary` |
| `:url_encoded_binary`, `Ash.Type.File` | `string` | `byte` |
| `:map`, `:keyword`, `:tuple` | `object` | - |
| `:vector` | `array` of `number` | - |
| `:term`, `:function` | `{}` (any) | - |
| `{:array, type}` | `array` | items: nested |
| `Ash.Type.Enum` implementors | `string` + `enum` | from `values/0` |
| `Ash.Type.NewType` wrappers | (subtype schema) | via `subtype_of/0` |

See `AshOaskit.TypeMapper` for unions, structs, embedded resources, and
custom types with a `json_schema/1` callback. A declared callback must return
a schema map; exceptions and malformed return values stop generation with the
custom type and attribute in the error instead of emitting a guessed schema.

Request schemas reject unknown action inputs and treat `require_attributes` as
non-null. Embedded inputs have separate action components: create inputs enforce
create requirements, while updates can accept partial values for existing embeds.
Replacement embeds and arrays without public IDs still use create requirements.
Whether an update can merge a partial value depends on the stored record, which
an OpenAPI document cannot inspect. Embedded action constraints and
`skip_unknown_inputs` are reflected in the input schemas.

Standard POST/PATCH routes document `fields` and configured `include` parameters.
Collection reads also document supported `filter`, `sort`, and `page` controls;
single-record GET routes omit those collection controls.

Native maps may use atom, string, or integer keys, but two keys that produce the
same JSON name (such as `:name` and `"name"`) are rejected before normalization.
This also applies to nested defaults, custom schemas, and specification extensions.
JSON scalar types, including the distinction between integers and floats, are preserved.

Component names come from each resource's JSON:API `type`, falling back to the
resource module's final segment. If two resources resolve to the same name,
generation fails with both modules and the conflicting component name. Give
such resources distinct JSON:API types so `$ref` identity remains unambiguous.
Generated suffixes, action input names, embedded names, and the reserved
`JsonApiError`/`JsonApiErrorObject` components share the same namespace. Collisions
in that namespace also raise; for example, `Post` and `PostCollection` would both
claim `PostCollectionResponse`.

### Constraint Mapping

| Ash Constraint | JSON Schema |
|----------------|-------------|
| `:min_length` | `minLength` for strings; `minItems` for arrays |
| `:max_length` | `maxLength` for strings; `maxItems` for arrays |
| `:min` | `minimum` |
| `:max` | `maximum` |
| `:match` (Regex) | `pattern` |
| `:one_of` | `enum` |
| array `:items` | Constraints on the nested item schema |
| array `:nil_items?` | Nullable item schema |
| UUIDv7 `:strict?` | Version 7 UUID pattern |

## Router Integration

The macro detects whether you use Phoenix or `Plug.Router`. Place it before
a catch-all route.

```elixir
defmodule MyAppWeb.Router do
  use MyAppWeb, :router

  use AshOaskit.Router,
    spec: MyAppWeb.ApiSpec,
    open_api: "/openapi",
    redoc3: "/redoc"
end
```

- `GET /openapi.json` — the spec, served from cache (`?pretty=1` to format)
- `GET /redoc` — Redoc 3 UI. Use `redoc: "/redoc"` for Redoc 2.
  The two versions accept different `redoc_config` options.

To serve OpenAPI 3.0 and 3.1 side by side, define one module per version.

```elixir
use AshOaskit.Router,
  spec: [{"3.1", MyAppWeb.ApiSpecV31}, {"3.0", MyAppWeb.ApiSpecV30}],
  open_api: "/openapi"

# GET /openapi.json     -> 3.1 (first entry)
# GET /openapi/3.1.json -> 3.1
# GET /openapi/3.0.json -> 3.0
```

<details>
<summary>Legacy domains mode (deprecated)</summary>

Passing `:domains` directly regenerates the spec on every request and emits
a compile-time deprecation warning.

```elixir
use AshOaskit.Router,
  domains: [MyApp.Blog, MyApp.Accounts],
  open_api: "/docs/openapi",
  title: "My API",
  version: "1.0.0"
```

Migrate by moving the options into a spec module (`use AshOaskit`) and
passing it as `spec:`.

</details>

## AshJsonApi Integration

This example assumes `MyApp.Blog.Post` defines the listed actions.

```elixir
defmodule MyApp.Blog do
  use Ash.Domain, extensions: [AshJsonApi.Domain]

  json_api do
    routes do
      base_route "/posts", MyApp.Blog.Post do
        get :read
        index :read
        post :create
        patch :update
        delete :destroy
      end
    end
  end

  resources do
    resource MyApp.Blog.Post
  end
end
```

## Try It Interactively

Open the quick start in Livebook to generate and validate a document from
a small AshJsonApi domain.

[![Run in Livebook](https://livebook.dev/badge/v1/blue.svg)](https://livebook.dev/run?url=https%3A%2F%2Fraw.githubusercontent.com%2Ffuthr%2Fash_oaskit%2Fmain%2Fnotebooks%2Fquickstart.livemd)

- **[Quick Start](https://livebook.dev/run?url=https%3A%2F%2Fraw.githubusercontent.com%2Ffuthr%2Fash_oaskit%2Fmain%2Fnotebooks%2Fquickstart.livemd)** -
  Generate and validate a spec from a tiny AshJsonApi domain.
- **[Schema Generation](https://livebook.dev/run?url=https%3A%2F%2Fraw.githubusercontent.com%2Ffuthr%2Fash_oaskit%2Fmain%2Fnotebooks%2Fschema_generation.livemd)** -
  Learn public fields, constraints, nullable values, embedded resources, custom types, and input schemas.
- **[Routes and JSON:API](https://livebook.dev/run?url=https%3A%2F%2Fraw.githubusercontent.com%2Ffuthr%2Fash_oaskit%2Fmain%2Fnotebooks%2Froutes_and_json_api.livemd)** -
  Inspect generated paths, operations, query parameters, and relationship endpoints.
- **[Serving, Customization, and Validation](https://livebook.dev/run?url=https%3A%2F%2Fraw.githubusercontent.com%2Ffuthr%2Fash_oaskit%2Fmain%2Fnotebooks%2Fserving_customization_validation.livemd)** -
  Serve specs, add security/webhooks/extensions, export files, and validate with Oaskit.
- **[Architecture Deep Dive](https://livebook.dev/run?url=https%3A%2F%2Fraw.githubusercontent.com%2Ffuthr%2Fash_oaskit%2Fmain%2Fnotebooks%2Farchitecture_deep_dive.livemd)** -
  Walk through the generator pipeline and extension points.

## Development

```bash
mix test            # Run tests
mix check --no-retry # Run quality checks
mix docs            # Generate documentation
mix coveralls.html  # Check test coverage
mix bench           # Regenerate Benchee Markdown reports under bench/output/
```

See the [benchmark methodology and recorded results](bench/benchmarks.md).
The reports are included in ExDoc under **Benchmarks**.

## References

- [OpenAPI Specification](https://spec.openapis.org/oas/latest.html)
- [Ash Framework](https://ash-hq.org/)
- [AshJsonApi](https://hexdocs.pm/ash_json_api)
- [Oaskit](https://hexdocs.pm/oaskit)
- [JSON Schema](https://json-schema.org/)

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

## License

MIT License. See [LICENSE.md](LICENSE.md) for details.
