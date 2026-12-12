---
name: library-docs
description: Write or revise consumer-facing API claims and executable examples in README, HexDocs, usage rules, guides, Livebooks, moduledocs, or release notes. Verify signatures, options, OpenAPI versions, optional dependencies, and generated behavior. Skip routine status messages and purely stylistic edits without contract claims.
user-invocable: false
---

# Library documentation

Start with the reader's task and the public entry point. Keep the example
in the document where the reader needs it.

1. For installation or upgrade guidance, compare the released tag or
   Hex package with [mix.exs](../../../mix.exs). Label checkout-only changes.
   A matching project version can hide changes to dependency constraints.
   Distinguish required dependencies from optional integrations.
2. Check names, arities and options at the layer shown. For `AshOaskit.spec/1`,
   `:version` selects the OpenAPI format and `:api_version` sets `info.version`.
   Check the separate `SpecBuilder` callback contract before reusing those
   names. A builder can return atom keys where the public document has strings.
3. Use a real fixture for output claims. Check an operation, schema or payload
   the reader relies on. Explain field visibility, omission, nullability or
   cache reuse where it affects the result. Keep README and `usage-rules.md`
   type tables aligned. Link to the owning guide for detail.
4. Execute changed examples with existing tools. A doctest needs a corresponding
   `doctest` declaration in the test suite. For longer examples, check the
   domain, resource, spec module and router together. Check local links and
   heading anchors after moving sections. Build HexDocs with
   `mix docs --warnings-as-errors` when relevant.
5. For Livebook changes, read [the notebook verifier](../../../scripts/verify_notebooks.exs)
   before running `mix run scripts/verify_notebooks.exs` with checkout
   dependencies. Check prerequisites, disk space and output paths first.
   Remove only disposable outputs created by the run.

Read [usage rules](../../../usage-rules.md) for consumer conventions,
[the facade](../../../lib/ash_oaskit.ex) and
[spec module behavior](../../../lib/ash_oaskit/spec.ex) for API examples,
or [contribution guidance](../../../CONTRIBUTING.md) for development commands,
only when the target text depends on them.

Report which examples ran, the versions and dependency sources used, and
any unverified claims. Keep schematic examples distinct from observed output.
For guidance-only edits, check metadata, references and selection criteria
without installing dependencies or building packages.
