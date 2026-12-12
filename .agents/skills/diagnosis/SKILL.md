---
name: diagnosis
description: Diagnose failing generation or validation, cross-version regressions, schema/payload mismatches, unexpected warnings, or optional-integration failures. Reproduce the smallest failing Ash resource, route, or consumer path and fix its cause. Skip feature planning without an observed failure.
user-invocable: false
---

# Diagnosis

Start with the command, failing input, OpenAPI version, loaded optional
modules and actual error or document fragment. Use the caller or test to
fill in missing details.

1. Minimize the reproduction while preserving the failure. Use existing
   fixtures where possible and keep the expected behavior explicit. Check
   the other OpenAPI version when it can distinguish a version-specific cause.
2. Trace the value through version selection, its builder and normalization.
   Choose a probe that distinguishes the likely causes. For an unexpected
   warning, run the suspected test alone. Use `ExUnit.CaptureLog.with_log/1`
   to inspect the returned schema and warning together. Check whether the
   input should use the documented fallback or has lost a supported mapping.
3. Fix the owner of the mismatch. If a probe disproves a hypothesis,
   remove only its exploratory edits. Preserve unrelated work and useful
   diagnostics. Revisit schema ownership, route identity, cache state and
   OpenAPI version before adding retries or rescue clauses.
4. For a defect, show that the regression fails on the original behavior
   and passes after the fix. For an expected fallback, assert the specific
   output and warning in the focused test. Rerun the affected public entry
   point. Record the fixture, source revision, version and cache mode.

Choose the source that owns the symptom.

- Type or null mismatch: [TypeMapper](../../../lib/ash_oaskit/core/type_mapper.ex)
  and [Nullable](../../../lib/ash_oaskit/schemas/nullable.ex).
- Missing or colliding components:
  [SchemaBuilder](../../../lib/ash_oaskit/schemas/schema_builder.ex) and
  [reference validation](../../../lib/ash_oaskit/schemas/references.ex).
- Ambiguous output keys or normalization failures:
  [JsonKeys](../../../lib/ash_oaskit/core/json_keys.ex) and
  [OpenApi](../../../lib/ash_oaskit/open_api.ex).
- Route collisions or unexpected operation IDs:
  [PathRegistry](../../../lib/ash_oaskit/core/path_registry.ex).
- Actual response data differing from generated schemas:
  [serialized payload tests](../../../test/ash_oaskit/serialized_payload_test.exs).

Report the reproduction, cause, fix and fresh verification results. If an
optional package or consumer environment is unavailable, explain what
remains unverified.
