---
extends: [feature]
when: "Add a feature: A user-visible feature needs a clear brief, explicit acceptance checks, and independent live verification before merging."
---

### Add a feature, with the house steps

Generated from `process/playbooks.toml` in komputa-practice. Do not edit it: change that file.

- **After** "Trace the affected subsystem."
  When requirements are ambiguous, run `/grill-me` first and inspect callers/tests before designing on top of assumptions.

- **After** "Trace the affected subsystem."
  Write a concise Brief/Plan Artifact (`RequestFeedback: true`) naming risks, non-goals, PR slice(s), and concrete acceptance checks; optionally run Google Stitch (`stitch` MCP) if adding new UI surfaces.

- **After** "`architect` for the shape."
  Decide where logic lives: vertical slice, functional core, and boundary validation. Skill: `house-architecture`.

- **After** "Delegate code-writing to a subagent"
  Build with the house rules for the project's language. Skill: `house-python`, `house-typescript`, `house-dotnet`, `house-shell`.

- **Before** "Verify on the matching surface."
  Test domain rules and the happy path; add failure tests for risks ranked High.
