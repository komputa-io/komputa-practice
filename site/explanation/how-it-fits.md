---
title: How it fits
description: The three ownership layers of Komputa Practice, how rules and guards reach every agent, and how review findings climb the funnel.
sidebar:
  order: 1
---

Komputa Practice separates three concerns with distinct owners and lifecycles:

| Layer | What it holds | Owner |
|---|---|---|
| **The practice** (`komputa-practice`) | Working rules (`rules/`), PreToolUse guards (`gates/`), client adapters (`adapters/antigravity/`, `adapters/pi/`), bundled house skills (`skills/house-*`, `skills/briefing`, `skills/herdr`, `skills/practice-help`, `skills/standards-feedback`), Copier project template (`template/`), and these docs. | Shared across every team and public users. |
| **A project repo** | Source code, tests, `scripts/gate.sh`, CI workflows, `.copier-answers.yml`, and `AGENTS.md` (with `CLAUDE.md` importing `@AGENTS.md`) holding only project-specific facts: profile, forge, and map. | That repository's engineering team. |
| **Your environment** | Forge credentials, secret-manager command (`vault_command`), personal model sheet, and optional org-level `komputa-env.yml`. | The individual engineer or organisation — never committed to the practice. |

Nothing in `komputa-practice` hardcodes personal hosts, private registries, or credentials. Where a guard or script needs an environment value, it reads an environment variable (such as `HOOK_SECRET_TOOL`) or the repository's `AGENTS.md`.

## How rules and guards reach every agent

- **Skills** follow the open Agent Skills format (`skills/<name>/SKILL.md` plus `references/`). `scripts/install.sh` links them into Antigravity, Pi, and Claude Code so every agent loads `house-architecture` and the relevant language skill when the task matches.
- **Rules** live in `rules/working-rules.md` (kept concise so it stays well within every client's rule budget) and load automatically via the Antigravity adapter, Pi `@path` import expansion, or `~/.claude/CLAUDE.md`. Project-level rules live in `AGENTS.md` with `CLAUDE.md` importing `@AGENTS.md`.
- **Guards** in `gates/` implement a single tool-call contract (`gates/CONTRACT.md`). Antigravity runs them via `adapters/antigravity/dispatch.mjs` (`BeforeTool`), Pi via `adapters/pi/dispatch.ts`, and Claude Code via `gates/gates.json` (`PreToolUse`). `gates/check-live.sh` detects drift between your checkout and live installed guards.

## Precedence when instructions disagree

1. The repository's `AGENTS.md` (or an ADR in that repo) wins for that repository.
2. Bundled house skills (`skills/house-*`) win over third-party skills or generic workflows.
3. General defaults apply everywhere else.

## How a review finding becomes a permanent defence

A recurring mistake caught in review is treated as a gap in the practice, not merely a one-off bug. `skills/standards-feedback` routes each finding to the highest layer of the [quality funnel](/explanation/quality-funnel) that can hold it:

- **Project-specific issue**: fix in the repo or file an issue there.
- **Missing or unclear rule**: update the relevant house skill in `komputa-practice`.
- **Buried rule**: promote key invariants from `references/` into `SKILL.md`.
- **Unenforced rule**: add a deterministic check (lint rule, compiler diagnostic, template gate step, or PreToolUse guard) and record it in the [Enforcement matrix](/reference/enforcement).
- **Missing project decision**: add a question to `copier.yml`.

Prefer an automated check over extra prose. Merged improvements propagate to engineers via `git pull && scripts/install.sh --agent <client> --apply` and to repositories via `copier update`.
