# Compatibility and migration

Regenerate snapshots and clients after a contract change. Put application
changes in `SpecModifier` so they apply each time you generate the document.

- This checkout requires Ash 3.43.0+, Spark 2.7.6+, Plug 1.21.0+,
  Oaskit 0.18.x, JSV 0.28.0+ and Decimal 3.2.1+.
  Optional integrations require AshJsonApi 1.9.0+, Phoenix 1.8.18+ and Igniter 0.6.29+.
  JSV 0.28 allows idna 8. Run `mix hex.audit` in your application to check
  the versions selected by its own lockfile.
  Configure `config :ash, default_string_length_count: :codepoints` in the consuming app.
- Decimal output and defaults are exact strings. Decimal inputs may also be numbers.
  Decimal bounds are recorded in `x-ash-minimum`/`x-ash-maximum`; Ash enforces them.
- Times and naive datetimes use `format: "time-local"` and
  `format: "date-time-local"` from the OpenAPI Format Registry, with a local
  ISO 8601 string pattern. Their serialized values have no timezone offset and do
  not satisfy RFC 3339 `time`/`date-time`. UTC datetimes retain
  `format: "date-time"`. Regenerate clients after upgrading. Oaskit 0.18
  validates both formats, and `Oaskit.Plugs.ValidateRequest` casts matching
  request values to `Time` and `NaiveDateTime`. A plain
  `JSV.build!(schema, formats: true)` raises on them; build with
  `Oaskit.default_jsv_opts()`. Both formats require a four-digit year. Patterns
  describe the local string shape; Ash still validates calendar dates.
- `{Name}Resource` describes a resource object, `{Name}Response` a member document,
  and `{Name}CollectionResponse` a document whose `data` is an array.
- Output attributes are not required: sparse fieldsets and authorization may omit them.
  Nullability and whether a member is required are independent.
- Input components reflect each route's action, accepted attributes, defaults, and
  argument placement. Routes with different body contracts get distinct component names.
- Filter operator names follow Ash, including `not_eq`, `string_starts_with`,
  `string_ends_with`, `has`, and `intersects`. Pagination follows the action's capabilities.
- Included-resource schemas follow configured public include paths. Unknown types warn
  and produce unconstrained schemas instead of incorrect string schemas. Define a custom
  type's `json_schema/1` callback when its wire representation is known. `Ash.Type.Range`
  needs an application-defined JSON representation; upstream does not serialize it to JSON.
- A route's `name` is its operation ID, as in AshJsonApi's own generator; unnamed routes
  get generated IDs. Duplicate generated operation IDs, and generated IDs that collide with
  a route name, receive stable method/path suffixes. Duplicate route names or explicit IDs
  and conflicting path/method declarations raise instead of overwriting routes.
- Automatic upload documentation uses AshJsonApi's `multipart/x.ash+form-data`: a JSON
  `data` part refers to arbitrarily named uploaded parts. Do not assume the legacy
  low-level `MultipartSupport.build_multipart_schema/2` helper describes this protocol;
  use the generated operation's request body.
- Security helpers emit an empty operation-level security list for public operations
  and document rate-limit headers on responses, not requests.

Generation normalizes the document and checks local schema references. Full OpenAPI
validation is explicit with `AshOaskit.validate/1` or `validate!/1`.

Oaskit 0.17 serializes concurrent builds of a cached spec. Applications using
`Oaskit.Plugs.ValidateRequest` should review its changed parameter casting:
an integer/string union now casts `"007"` to `7`. Its JSON error responses also
omit intermediary schema errors since 0.16. These changes apply to Oaskit's
request validation and error handlers; AshOaskit's generation options are unchanged.

Oaskit 0.18 serves Redoc 3. `AshOaskit.Router` exposes it as `redoc3: "/path"`, and
examples now use it. Existing `redoc: "/path"` routes keep serving Redoc 2. Redoc 3
takes different `redoc_config` options; follow the
[Redoc 3 migration guide](https://redocly.com/docs/redoc/v3.x/config-migration) when
switching a route.

CI exercises current dependencies, minimum runtime dependencies, optional integrations,
and a built-package consumer without optional integrations. Local checks are:

```sh
mix check --no-retry
mix coveralls
mix docs --warnings-as-errors
mix run scripts/verify_notebooks.exs
mix run scripts/verify_consumer.exs minimal
mix run scripts/verify_consumer.exs minimum
mix run scripts/verify_consumer.exs integrations
mix run scripts/verify_consumer.exs locked
```

Consumer fixtures resolve without dependency overrides. The selected compatible
minimum set uses Jason 1.4.5: Jason 1.4.0–1.4.4 exclude Decimal 3 and cannot be
combined with this library's Decimal 3.2.1 floor. The `locked` fixture copies
the checkout lockfile into an isolated consumer. The other fixtures resolve afresh.
Each fixture audits its own lock.
They exercise spec generation and Plug serving. Integration fixtures also exercise
Phoenix introspection and Igniter scaffolding. Notebook checks evaluate executable
cells and validate their generated specs, excluding setup and marked snippets.

### Checking pagination links

AshJsonApi 1.9.0 emits literal brackets in the query keys of offset pagination
links. A strict URI validator can reject the resulting collection. The
serialized-payload test percent-encodes those brackets before checking URI
formats. Test the unmodified response in your application as well. With a
count of one and a limit of ten, the serializer also produced a last-page
offset of `-9`. Check the last link before following it.

### Optional integrations

For the optional installer, avoid Igniter 0.8.1–0.8.3. Those releases are affected by
terminal escape injection in package confirmation prompts; Igniter 0.8.4 fixes
[GHSA-cj7w-j579-gc42](https://github.com/ash-project/igniter/security/advisories/GHSA-cj7w-j579-gc42).
The checkout locks the patched release. Applications manage their own lockfiles.

The dependency refresh also locks Plug.Crypto 2.2.1, which prevents secret key base
values from appearing in logs after invalid arguments (CVE-2026-105963). Update
consumer lockfiles with `mix deps.update plug_crypto`; see its
[changelog](https://github.com/elixir-plug/plug_crypto/blob/v2.2.1/CHANGELOG.md).

For applications using Ash 3.37 or newer with keyset pagination, follow Ash's
[keyset signing guidance](https://hexdocs.pm/ash/3.37.0/backwards-compatibility-config.html#keyset_signing_secret)
to configure `:keyset_signing_secret` in the application. Keep the production
secret outside source control. Enabling signing or rotating the secret invalidates
existing cursors, so affected clients must restart from the first page. Generated
`page[after]` and `page[before]` parameters remain opaque strings that clients pass
back unchanged.

Publishing additionally requires a package-scoped `HEX_API_KEY` in the protected
`hex-publish` environment. An existing repository secret cannot be read back for migration;
a maintainer must provision the environment secret and remove the repository-scoped copy.
