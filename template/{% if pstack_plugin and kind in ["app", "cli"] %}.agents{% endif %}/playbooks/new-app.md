---
extends: [feature]
when: "Start a new app: The data model, public contract, and module boundaries are the costliest things to change later."
---

### Start a new app, with the house steps

Generated from `process/playbooks.toml` in komputa-practice. Do not edit it: change that file.

- **Before** "Trace the affected subsystem."
  Do not dive into code while the idea is vague: pressure-test scope, constraints, and non-goals interactively first (in Antigravity: `/grill-me`).

- **After** "`architect` for the shape."
  Settle the data model, module boundaries, and public contract. Skill: `house-architecture`.

- **After** "Delegate code-writing to a subagent"
  Build autonomously slice by slice with the house rules for the project's language (use `/goal` for overnight or multi-PR loops). Skill: `house-python`, `house-typescript`, `house-dotnet`, `house-shell`.

- **Before** "Verify on the matching surface."
  Add health checks, alerts, background jobs, and OpenTelemetry instrumentation as the service takes shape. Skill: `house-otel`.

- **Before** "Verify on the matching surface."
  Set up the delivery pipeline, immutable pins, and short-lived deploy credentials. Skill: `house-delivery`.
