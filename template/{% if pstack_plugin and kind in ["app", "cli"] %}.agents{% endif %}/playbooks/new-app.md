---
extends: [feature]
when: "Start a new app: The data model, the contract and the module boundaries are the costly things to change later."
---

### Start a new app, with the house steps

Generated from `process/playbooks.toml` in komputa-practice. Do not edit it: change that file.

- **Before** "Trace the affected subsystem."
  When the idea is vague, pressure-test it first. It ends hardened, killed or clearer. Skill: `forge-idea`.

- **After** "`architect` for the shape."
  Settle the data model, the module boundaries and the public contract. Skill: `house-architecture`.

- **After** "`architect` for the shape."
  For screens, prototype two or three options and pick from the evidence; do not take the first design. Skill: `design-review`, `impeccable`, `design-taste-frontend`, `hallmark`, `emil-design-eng`, `apple-design`, `open-design`.

- **After** "`architect` for the shape."
  Review the chosen design with several independent passes before you build it. Skill: `design-review`.

- **After** "`architect` for the shape."
  Write the short plan: one paragraph for each pull request, with its acceptance checks.

- **After** "Delegate code-writing to a subagent"
  Build with the language's house rules. Skill: `house-python`, `house-typescript`, `house-dotnet`, `house-shell`, `typescript-best-practices`.

- **Before** "Verify on the matching surface."
  Make a verification skill that drives the app the way a user does, before the first feature. Skill: `create-verification-skill`.

- **Before** "Verify on the matching surface."
  Add health checks, alerts, background jobs and tracing as the service takes shape. Skill: `house-otel`.

- **Before** "Verify on the matching surface."
  Set up the delivery pipeline, its pins and the deploy credentials. Skill: `house-delivery`.
