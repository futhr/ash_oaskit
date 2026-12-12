---
name: contract-impact
description: Trace compatibility impact before changing generated OpenAPI documents, Ash type mapping, resource or route scope, cached spec modules, Phoenix/Plug serving, Mix tasks, or the public Hex API. Identify affected consumers and checks. Skip prose-only edits without behavior claims.
user-invocable: false
---

# Contract impact

Identify the requested change, public entry point and expected output.
Resolve technical questions from callers and tests first.

1. Follow one resource, route or schema through the owning builder and
   normalization. For cached specs, include `Spec.build/2` and `modify_spec/1`.
   For route changes, include route gathering and resource scope.
2. Compare the public request and response shapes, component names, operation
   IDs and serialized JSON or YAML. Check both OpenAPI versions for shared
   behavior.
3. Identify which integrations the change reaches. Check optional module
   availability separately from behavior in a host that uses AshJsonApi,
   Phoenix, Igniter or a custom `SpecBuilder`.
4. Derive expected values independently of the builder. For each changed
   rule, identify the triggering input and an observable result. Where the
   rule constrains payloads, exercise both accepted and rejected examples.
5. Select focused owner tests and exercise the affected public entry point.
   For serialization claims, use [actual payload tests](../../../test/ash_oaskit/serialized_payload_test.exs).
   A valid schema can still reject the real response.

## Spec modules and caching

- Compare 3.0 and 3.1 using separate spec modules. The cache key contains
  the module and `cache_variant/0`. Changing `:version` alone on a call to
  `Spec.build/2` does not create another key.
- For variant changes, build A, build B, then read A again. Assert a
  distinct value for each variant and verify the last read skips generation.
  Use isolated keys and clean up persistent entries. Restore any application
  settings changed by the test.
- For normalization changes, exercise a built-in result, an unchanged
  atom-keyed custom builder result and a modified document. Use `===` to
  preserve numeric types. Check that invalid callbacks and unresolved local
  references raise before caching, then retry with a valid document.
  See [spec tests](../../../test/ash_oaskit/spec_test.exs).

## Selecting evidence

Read [the public facade](../../../lib/ash_oaskit.ex) and
[version routing](../../../lib/ash_oaskit/open_api.ex) for generation changes,
[spec modules](../../../lib/ash_oaskit/spec.ex) for caching/customization,
and [the generator](../../../lib/ash_oaskit/generators/generator.ex) for
resource scope and shared builder context. Read [mix.exs](../../../mix.exs) and
[consumer checks](../../../scripts/verify_consumer.exs) only when package or
optional-dependency compatibility is at stake. Inspect prerequisites and
temporary output paths before running the script.

The script tests an extracted archive in a temporary host. `minimal` resolves
the base dependencies, `minimum` pins the direct base dependencies to the
versions in the script, `integrations` pins the optional integrations and
`locked` checks the host against the checkout lock. Identify the mode used.
A checkout compile and a downstream project's adapter tests answer separate
questions.

Report the affected contract and consumers, the owning code, observed
before/after behavior, checks run and any compatibility questions left open.
