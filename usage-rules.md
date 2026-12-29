# AshOaskit Usage Rules

Use a spec module when your application serves or exports the same
document repeatedly. Use `AshOaskit.spec/1` for a fresh document.

## Spec Modules

```elixir
defmodule MyAppWeb.ApiSpec do
  use AshOaskit,
    domains: [MyApp.Blog],
    title: "My API",
    api_version: "1.0.0"

  @impl AshOaskit.Spec
  def modify_spec(spec) do
    put_in(spec, ["components", "securitySchemes"], %{
      "bearerAuth" => %{"type" => "http", "scheme" => "bearer"}
    })
  end
end
```

- A spec module caches the result of `modify_spec/1` by module and
  `cache_variant/0`. Define a separate module for each OpenAPI version.
- Response schemas use public fields and respect JSON:API visibility settings.
- Request bodies follow the routed action's `accept` list and public arguments.
- Use `resource_scope: :routed` to start with resources that contribute
  JSON:API routes. Referenced relationships and embedded resources can
  still add schemas.

## Programmatic API

```elixir
# Generate spec (defaults to 3.1)
AshOaskit.spec(domains: [MyApp.Blog])
AshOaskit.spec_30(domains: [MyApp.Blog])  # Force 3.0
AshOaskit.spec_31(domains: [MyApp.Blog])  # Force 3.1

# The API version appears in info.version
AshOaskit.spec(
  domains: [MyApp.Blog, MyApp.Accounts],
  version: "3.1",
  title: "My API",
  api_version: "2.0.0",
  description: "API description",
  servers: [%{"url" => "https://api.example.com"}],
  contact: %{"name" => "Support", "email" => "api@example.com"},
  license: %{"name" => "MIT"},
  resource_scope: :routed
)
```

Use `AshOaskit.SpecModifier.add_tags/2` to replace tag definitions in a batch.
The first occurrence determines display order. The last supplies the whole
definition. A callback that returns duplicate top-level names raises before
caching. Operation tags may still refer to groups without a declaration.

## CLI

```bash
# Export the document from your spec module
mix openapi.dump MyAppWeb.ApiSpec --pretty -o openapi.json

mix ash_oaskit.generate -d MyApp.Blog -o openapi.json
mix ash_oaskit.generate -d MyApp.Blog,MyApp.Accounts -v 3.0 -o openapi.yaml -f yaml
mix ash_oaskit.generate --domains MyApp.Blog --title "My API" --api-version 1.0.0
```

## Router Macro

Mount the spec in Phoenix or `Plug.Router` before a catch-all route.
Use `redoc3:` for Redoc 3 or `redoc:` for Redoc 2.

```elixir
use AshOaskit.Router,
  spec: MyAppWeb.ApiSpec,
  open_api: "/openapi",
  redoc3: "/redoc"
```

For two versions, set `spec: [{"3.1", MyAppWeb.ApiSpecV31}, {"3.0", MyAppWeb.ApiSpecV30}]`.
The first entry serves `/openapi.json`. Passing `domains:` directly to the
router is deprecated and regenerates the spec on every request.

## Domain Setup

```elixir
defmodule MyApp.Blog do
  use Ash.Domain, extensions: [AshJsonApi.Domain]

  resources do
    resource MyApp.Blog.Post
  end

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
end
```

## Resource Setup

```elixir
defmodule MyApp.Blog.Post do
  use Ash.Resource, domain: MyApp.Blog, extensions: [AshJsonApi.Resource]

  json_api do
    type "post"
  end

  attributes do
    uuid_primary_key :id

    # public? true is REQUIRED for fields to appear in the spec
    attribute :title, :string,
      public?: true,
      allow_nil?: false,
      constraints: [min_length: 1, max_length: 255]

    attribute :body, :string, public?: true, description: "Post content"
    attribute :status, :atom, public?: true, constraints: [one_of: [:draft, :published]], default: :draft
  end

  actions do
    defaults [:read, :destroy]
    create :create, accept: [:title, :body, :status]
    update :update, accept: [:title, :body, :status]
  end
end
```

## Type Mapping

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
| `{:array, type}` | `array` | - |
| `Ash.Type.Enum` implementors | `string` + `enum` | - |
| `Ash.Type.NewType` wrappers | (subtype schema) | - |

Custom `json_schema/1` callbacks must return a map and must not raise. Invalid
callbacks fail generation with type and attribute context; there is no silent
string fallback.

Action input objects reject unknown keys. `require_attributes` means a value
must be present and non-null. Embedded inputs reference separate action schemas;
updates permit partial existing embeds, but replacements and arrays without
public IDs retain create requirements. The stored record still determines whether
an embed can be updated. Respect embedded action constraints and explicitly
configured `skip_unknown_inputs`.

Standard POST/PATCH routes support sparse `fields` and configured `include`.
Only collection reads offer derived `filter`, `sort`, and `page` parameters.
On PATCH, path parameters select the record; same-named update arguments remain
in the body. `data` is required, but `data.id` is optional.

Do not mix keys that normalize to the same JSON name (`:name` and `"name"`, or
`200` and `"200"`). Ambiguous keys raise before normalization, including inside
defaults and custom schemas. Keep native JSON values in callbacks.

Give resources distinct JSON:API `type` values whenever their modules share a
final segment. Component-name collisions are rejected, and generated local
`$ref` targets are validated before the spec is returned.
Local pointer checks inspect schema structure, including atom-keyed callback schemas;
`$ref` text inside defaults, examples, enum/constant values, and vendor extensions is
literal data. External references and anchors require the caller's full validator.

## Constraint Mapping

| Ash | JSON Schema |
|-----|-------------|
| `:min_length` | `minLength` for strings; `minItems` for arrays |
| `:max_length` | `maxLength` for strings; `maxItems` for arrays |
| `:min` | `minimum` |
| `:max` | `maximum` |
| `:match` | `pattern` |
| `:one_of` | `enum` |
| array `:items` | Constraints on the nested item schema |
| array `:nil_items?` | Nullable item schema |
| UUIDv7 `:strict?` | Version 7 UUID pattern |

## Nullability and omission

For a nullable string, OpenAPI 3.0 uses `nullable: true` and OpenAPI 3.1
uses `type: ["string", "null"]`. Check the enclosing schema's `required`
list separately to determine whether a field may be omitted.

## Configuration

```elixir
config :ash_oaskit,
  version: "3.1",
  title: "My API",
  api_version: "1.0.0"

# Dev only: regenerate the spec on code reload
config :ash_oaskit, cache_specs: false
```

## Testing

Check an operation and its schema alongside full document validation.
This example uses the domain and resource above.

```elixir
test "the Blog API documents the posts collection" do
  spec = MyAppWeb.ApiSpec.spec()

  assert spec["openapi"] == "3.1.0"
  assert spec["paths"]["/posts"]["get"]["responses"]["200"]
  assert spec["components"]["schemas"]["PostAttributes"]["properties"]["title"]["type"] == "string"
  assert {:ok, _} = AshOaskit.validate(spec)
end
```
