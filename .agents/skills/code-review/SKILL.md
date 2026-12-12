---
name: code-review
description: Review AshOaskit changes or a released Hex version for correctness, tests that pass despite regressions, redundant generation work, field visibility, caching, serving and optional integrations. Use for code reviews and requested security audits. Route example-only edits to library-docs.
user-invocable: false
---

# Code review

Start with the intended behavior, diff or release tag and available test
results. Read changed code alongside its callers and fixtures. Include
uncommitted changes in the review and identify which predate the task.

- Generated contracts: compare actual 3.0/3.1 output for the affected shape;
  check request/response semantics, component ownership, recursion, reference
  resolution, route collisions, and serialized consumer behavior. A static
  schema assertion and a real payload validation establish different evidence.
  Challenge the changed invariant with a plausible broken result: lost enum/
  composition constraint after nullable conversion, private fields exposed,
  literal example `$ref` traversed as a schema, unresolved recursion or cached
  output contaminated by a different version. Expected values must not simply
  call the same builder under review.
- Optional integrations and serving: check compile-time module availability,
  generated macros/routes, content type, format handling, request inputs, and
  cache/customization boundaries reached by the change.
- Security and errors: follow external input to atom creation, filesystem or
  process operations, and error handling. Report a concrete reachable path,
  rather than treating a suspicious token as proof of a vulnerability.
- Tests can pass without checking a value. In Elixir, `%{} = paths` matches
  any map. Use `assert paths == %{}` when no routes are expected. For a
  routed domain, assert a specific path, method and response before iterating.
  Avoid conditional assertions that disappear for empty results. Confirm a
  private fixture exists and check its name is absent from the public schema.
  Review [integration tests](../../../test/ash_oaskit/integration_test.exs)
  and [Oaskit consumers](../../../test/ash_oaskit/oaskit_integration_test.exs)
  when generation or serving changes.
- For performance claims, compare the same inputs and dependency versions.
  Separate a cache hit from an uncached build. Check document equality before
  timing, alternate run order and report the fixture, sample size and units.
- Guidance and skills: assess descriptions against realistic matching and
  nonmatching tasks, instruction ownership, supported commands, file references,
  and discovery/tracking boundaries. Metadata checks establish structural
  validity, not proof that a client selected or followed a workflow.
- Package or release changes: inspect `mix.exs`, affected workflow jobs, and
  [release controls](../../../CONTRIBUTING.md#releasing). Distinguish local
  checks from remote CI and external controls that were actually observed.
  Read the archive-consumer script before use: `minimal`, `minimum`,
  `integrations` and `locked` inputs establish different proof. Keep extracted archive, actual host and
  published registry results separate. An unavailable package lane does not
  prevent substantive source review and cannot become a compatibility pass.

Output: actionable findings ordered by impact, each with `path:line`, the
trigger, consequence, evidence, and smallest useful fix. Separate confirmed
defects from questions requiring unavailable evidence. If there are no
findings, state the reviewed scope and verification limits; do not imply that
unexecuted checks passed or add approval gates.

## Requested security audits

Record the revision, working-tree scope, selected dependency sources and actual
public generation or serving boundary. Distinguish trusted resource/route DSL
from request-controlled input. Trace response visibility, writable action inputs,
route scope and serialized output against the runtime contract; sensitive
write-only inputs and private response fields have different roles. For cached
specs, follow version, customization and caller configuration into the cache key.

Challenge each candidate against the strongest current control. A confirmed
finding needs a reachable caller-to-output trace and evidence for its consequence;
keep decisive unobserved facts as `needs_validation`, without a severity, and
reject disproved claims. Use bounded synthetic resources and ordinary Plug tests
for authorized regressions. Hostile native or availability execution needs
verified isolation and task authority; missing execution proof does not prevent
source review. Do not infer host authorization or deployment safety from a
generated security scheme. State the single-reviewer limit when independent
delegation is unavailable or unauthorized, and keep audit reports out of Git
unless explicitly requested there.

Method background: [Cloudflare's source-first audit workflow](https://github.com/cloudflare/security-audit-skill/tree/c1c8a8c1471069fb0e188eeaff69b8e8db6564a8/skills/security-audit).
