---
title: Introduction
description: What Komputa Practice is, the five-layer quality funnel, the six roles, what engineers own versus what agents execute, and core terminology.
sidebar:
  order: 1
---

Komputa Practice is an engineering methodology and toolchain for shipping production software with AI coding agents. It works for a single lead engineer and scales cleanly to engineering teams (see [Use it in a team](/guides/team)). Engineers own product direction, architecture decisions, and risk sign-off; agents implement inside deterministic guards; an independent verifier checks every user-facing change; and repository CI enforces the same baseline on every pull request.

This page explains how the system fits together before you install anything. Ready to install? Jump straight to [Set up your agent](/start/set-up) or the [Quickstart](/start/quickstart).

## The problem

AI coding agents generate code faster than humans can manually review it. When human review is the primary quality gate, reviewers drown in formatting, type, security, and regression checks that machines catch faster and more consistently.

The practice answers with one rule: **catch every mistake at the highest layer that can hold it**, reserving human review for architecture, business risk, and product judgment.

<img class="figure-light" src="/figures/quality-funnel.png" alt="A funnel of five layers that catch mistakes: codebase, static analysis, verification, prose and human review, with an arrow that moves each lesson up.">
<img class="figure-dark" src="/figures/quality-funnel-dark.png" alt="A funnel of five layers that catch mistakes: codebase, static analysis, verification, prose and human review, with an arrow that moves each lesson up.">

1. **Codebase** — strong domain types and boundaries make invalid states unrepresentable.
2. **Static analysis & guards** — PreToolUse guards, linters, type checkers, and security scanners refuse mistakes automatically.
3. **Verification** — an independent verifier agent runs acceptance checks on the real artifact.
4. **Prose** — concise working rules and language skills guide judgment where no static check exists.
5. **Human review** — engineers make the high-leverage calls on scope, risk, and taste.

[The quality funnel](/explanation/quality-funnel) walks through each layer and how review findings climb the funnel over time.

## Six roles

Rather than treating an agent as an undifferentiated code generator, the practice separates delivery into six distinct roles. One session wears the first five in sequence; a separate agent always plays Reviewer so the author never grades its own work.

<img class="figure-light" src="/figures/roles.png" alt="Engineers direct the work. One agent wears five roles in turn: Shaper, Architect, Designer, Developer and DevOps. An independent Reviewer verifies the live change. Deterministic guards and gates refuse what must never run.">
<img class="figure-dark" src="/figures/roles-dark.png" alt="Engineers direct the work. One agent wears five roles in turn: Shaper, Architect, Designer, Developer and DevOps. An independent Reviewer verifies the live change. Deterministic guards and gates refuse what must never run.">

| Role | What it owns | Tools & bundled skills |
|---|---|---|
| Shaper | Clarifies intent, constraints, and acceptance criteria before coding starts. | `/grill-me`, native `/plan`, `practice-help` |
| Architect | Shapes domain boundaries, vertical slices, and data isolation. | `house-architecture` |
| Designer | Prototypes and reviews user-facing screens and interactions. | Native design/browser tools or optional external design tools |
| Developer | Implements slices and risk-proportionate tests. | `/goal`, `house-python`, `house-typescript`, `house-dotnet`, `house-shell` |
| DevOps | Configures CI/CD, security scans, telemetry, and release rollouts. | `house-delivery`, `house-otel` |
| Reviewer | Verifies acceptance checks live and reads the diff independently. | `/verify` / independent verifier subagent, `/learn` (`standards-feedback`) |

[The six roles](/explanation/roles) details what each role hands off and which decisions stay with engineers.

## What engineers own vs. what the agent executes

| Engineer / Operator | Agent |
|---|---|
| Defines the goal, constraints, and acceptable risk. | Clarifies open questions, proposes a risk tier, and writes a concise plan. |
| Approves the plan (or narrows scope) and says go. | Builds one pull request per slice with risk-proportionate tests. |
| Reviews the verification report and architectural trade-offs. | Runs the full repo gate and delegates independent verification. |
| Decides money, security risk, data migrations, and product taste. | Merges on green CI (unless repo policy holds merges for human approval) and reports results. |

Whenever a decision can be settled by reading the repo or running a test, the agent resolves it, states `Default taken:`, and keeps moving instead of stalling on trivial questions.

## Your first hour

1. Read this introduction (10 minutes).
2. Install for your agent: [Set up your agent](/start/set-up) — **Antigravity** (recommended), **Pi**, or **Claude Code** (10 minutes).
3. Run the [Quickstart](/start/quickstart) on the sample repo to watch a guard refuse a forced push and a full tier-2 slice move through the funnel (30 minutes).

Every optional component can be adopted incrementally:

| Optional piece | When to add it |
|---|---|
| [Quickstart](/start/quickstart) | When you want a safe sandbox to test every layer end to end. |
| Copier project template | When you start a new repository or standardize CI and gates on an existing codebase. |
| Optional `pstack` plugin | When you want third-party multi-step playbooks (`poteto-mode`) on Claude Code or Pi. Built-in Antigravity workflows and the four parity commands (`/grill-me`, `/goal`, `/verify`, `/learn`) installed by `scripts/install.sh` cover the core workflow without `pstack`. |
| Herdr, watcher & [Operator Inbox](/guides/operator-inbox) | When you run parallel worker terminals or unattended overnight sessions. |

## How the pieces fit

<img class="figure-light" src="/figures/how-it-fits.png" alt="How the pieces fit: the practice repo's rules, guards and skills install into Antigravity, Pi or Claude Code. The agent builds and verifies pull requests against repos created from the Copier project template.">
<img class="figure-dark" src="/figures/how-it-fits-dark.png" alt="How the pieces fit: the practice repo's rules, guards and skills install into Antigravity, Pi or Claude Code. The agent builds and verifies pull requests against repos created from the Copier project template.">

- **Rules, guards, and skills** live in `komputa-practice` and install into Antigravity, Pi, or Claude Code via `scripts/install.sh`.
- **Your agent** loads `AGENTS.md` (with `CLAUDE.md` importing `@AGENTS.md` for Claude Code), runs inside the PreToolUse guards, and delegates verification to a fresh subagent.
- **The Copier template** seeds each repository with `scripts/gate.sh`, `.githooks/pre-commit`, CI workflows, security scans, and project-level `AGENTS.md`.

[How it fits](/explanation/how-it-fits) explains ownership boundaries and how lessons feed back into standards.

## Words you will meet

| Word | Meaning |
|---|---|
| Operator | The engineer directing the agent and approving high-impact decisions. |
| Agent | The coding harness executing work: **Antigravity** (primary), **Pi**, or **Claude Code**. |
| Skill | A directory containing `SKILL.md` and focused references loaded on demand for a specific engineering domain. |
| Rule | A written instruction in `rules/working-rules.md`. Prose guides judgment; guards and gates enforce hard limits. |
| Guard | A deterministic script in `gates/` that runs before a tool call and refuses unsafe actions (forced push, secret write, credential read, destructive delete, name-based process kill). |
| Gate | The repository's single verification script (`scripts/gate.sh`) covering format, lint, types, tests, secret scan, and dependency vulnerabilities. |
| Tier | Process weight matched to risk: **Tier 1** (docs/fix/refactor), **Tier 2** (feature/behaviour change), **Tier 3** (security, billing, auth, or irreversible data change). |
| Verifier | An independent agent that tests acceptance criteria on the real artifact and audits the diff without having written it. |
| Forge | Your Git host — GitHub or OneDev. |
| Playbook | An ordered procedure for a recurring task (new app, bug fix, feature, refactor). See [Playbooks](/guides/playbooks). |
| Template | The Copier project template that bootstraps and updates repo gates, linters, and CI (`copier update`). |

See [Terms](/reference/terms) for the full glossary.

## Next steps

- [Set up your agent](/start/set-up) (Antigravity, Pi, or Claude Code)
- [Quickstart](/start/quickstart)
- [Start your own project](/guides/start-your-own-project)
- [Evidence and safety](/explanation/evidence-and-safety)
