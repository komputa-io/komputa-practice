---
title: Tiers and reports
description: The three tiers, the Default taken line, and the code-ready message a worker sends.
---

## Tiers

Before the plan, each pull request goes in one tier, and the reply says which and why. Risk sets the tier, not the number of pull requests.

| Tier | When |
|---|---|
| 1. Change | A fix, a rename, docs, a refactor, or a pull request that adds no behavior a user sees |
| 2. Feature | A pull request that adds or changes behavior a user sees |
| 3. High risk | Security, publication of private content, money, data that cannot be restored, or a service other people depend on |

The process for each tier is in [The rules](/reference/rules). **What holds it:** prose. In an app or a command-line tool made from the template, the project's `CLAUDE.md` imports `.claude/pstack-mandate.md`, which turns on pstack for tier 2 and 3 in Claude Code and in Pi, and the template gate fails CI when the import is gone (a project made before the import keeps its SessionStart hook, which the gate also takes).

## The Default taken line

When an agent settles a question about the work by itself, it starts that line in its report with `Default taken:`. Sitrep Live lists each such line for the operator. **What holds it:** prose.

## The code-ready message

A worker sends its parent one message under 120 words: `PASS`, `PARTIAL`, `BLOCKED` or `ISSUES`, the stage (`code-ready` or `merge-ready`), the head commit, the pull request number, the counts and the report path. The full report goes to the file the brief names, by default `.audit/<terminal name>.report.md`. **What holds it:** `merge-on-green` sends the message with the head SHA and check totals that it read itself. The wording is prose.
