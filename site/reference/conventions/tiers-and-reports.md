---
title: Tiers and reports
description: The three tiers, the Default taken line, and the code-ready message a worker sends.
---

## Tiers

Before planning, classify each pull request into the lowest tier that matches its risk and state why in your reply. Risk sets the tier, not pull request count.

| Tier | When |
|---|---|
| 1. Change | A fix, rename, docs update, refactor, or any PR adding no user-visible behaviour |
| 2. Feature | A PR adding or changing user-visible behaviour |
| 3. High risk | Security, publishing private content, money, irrecoverable data, or a shared production service |

The required checks for each tier are defined in [The rules](/reference/rules).

**What holds it:** prose. In template projects that explicitly opt into `pstack_plugin`, `AGENTS.md` (imported by `CLAUDE.md`) includes `@.claude/pstack-mandate.md` for Tier 2 and Tier 3 pull requests (Tier 1 always stays in-session), and `scripts/gate.sh` checks that the mandate stays wired.

## The `Default taken:` line

When an agent settles a reversible ambiguity on its own instead of stalling, it records the choice in its summary starting with `Default taken:` along with the alternative the operator could pick instead. That makes assumptions easy to spot and reverse during review.

**What holds it:** prose.

## The code-ready message

When a Herdr worker completes a pull request, it sends its parent one concise message under 120 words containing: status (`PASS`, `PARTIAL`, `BLOCKED`, or `ISSUES`), stage (`code-ready` or `merge-ready`), head commit SHA, pull request number, check counts, and the report path (by default `.audit/<terminal name>.report.md`).

**What holds it:** `merge-on-green` populates the verified head SHA and check totals automatically; the message format is prose.
