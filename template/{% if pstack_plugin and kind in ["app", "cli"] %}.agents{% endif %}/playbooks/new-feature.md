---
extends: [feature]
when: "Add a feature: A feature a user sees needs a plan and a live run, or the checks prove the wrong thing."
---

### Add a feature, with the house steps

Generated from `process/playbooks.toml` in komputa-practice. Do not edit it: change that file.

- **After** "Trace the affected subsystem."
  When the brief says existing code already does something, prove it before you design on it. Skill: `blast-radius`.

- **After** "Trace the affected subsystem."
  Name the risks, then write the short plan with its acceptance checks.

- **After** "`architect` for the shape."
  Decide where the logic goes: the slice, the core and the boundary. Skill: `house-architecture`.

- **After** "Delegate code-writing to a subagent"
  Build with the language's house rules. Skill: `house-python`, `house-typescript`, `house-dotnet`, `house-shell`.

- **Before** "Verify on the matching surface."
  Test the domain rules and the happy path; add a failure test only where a mistake costs money, data or trust.

- **Before** "Verify on the matching surface."
  Before you report a speedup or a slowdown, vet the measurement. Skill: `benchmark-checklist`.
