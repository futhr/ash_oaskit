# Advisories in third-party packages are reported without failing the gate.
advisory = fn command ->
  ["sh", "-c", "#{command} || echo 'warning: #{command} reported advisories or could not finish'"]
end

[
  ## Don't run tools concurrently
  parallel: false,

  ## Don't print summary
  skipped: false,
  tools: [
    {:compiler, "mix compile --warnings-as-errors"},
    {:optional_deps,
     command: "mix compile --no-optional-deps --warnings-as-errors",
     env: %{"MIX_ENV" => "no_optional"}},
    {:formatter, "mix format --check-formatted"},
    {:credo, "mix credo --strict"},
    {:ex_unit, false},
    {:test, command: "mix test", env: %{"MIX_ENV" => "test"}},
    {:hex_audit, command: advisory.("mix hex.audit")},
    {:mix_audit, command: advisory.("mix deps.audit")},
    {:dialyzer, "mix dialyzer"},
    {:doctor, "mix doctor --summary"},
    {:sobelow, "mix sobelow --config"},
    {:ex_doc, false}
  ]
]
