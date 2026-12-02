---
description: Turn a correction or recurring lesson into a durable, versioned rule, test, or guard
argument-hint: "[lesson or mistake to prevent]"
---

# Learn — Compound a Lesson Into Standards

Turn the correction or lesson just discovered into a **permanent, version-controlled defence** — never leave lasting workflow rules only in local auto-memory.

Lesson / context: $ARGUMENTS

## How to apply the lesson

1. **Pick the highest layer of the quality funnel that can hold it:**
   1. **Codebase / types** — make the mistake unrepresentable in the API or domain model.
   2. **Static analysis, test, or guard** — add a linter rule, regression test, CI check, or PreToolUse guard so a machine refuses it automatically.
   3. **Versioned prose** — only when no higher layer fits, add 1–3 concise bullets to the repository's `AGENTS.md`, a project skill, or the team's practice repo (`standards-feedback`).
2. **Check whether the lesson earns its upkeep:**
   - Only add a permanent rule if the mistake is likely to recur and costs more than maintaining the check.
   - Check existing rules first so you update or replace stale wording instead of duplicating it.
3. **Propose the exact change:**
   - State **which layer** you chose and why no higher layer applies.
   - Show the exact file(s) to edit (`AGENTS.md`, test file, linter config, or skill).
   - Keep prose rules short, imperative, and concrete (no vague platitudes, no secrets or private hostnames).
4. **Apply once confirmed** (or immediately if the operator already asked you to save the rule), verify formatting/tests pass, and commit with the relevant change.
