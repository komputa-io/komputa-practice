---
title: Terms
description: Every word of the practice that a new reader may not know, in alphabetical order, with a link to where it is explained.
---

Use this page to look up a word. A word in **bold** inside an entry has its own entry. For the core concepts to read first, see [Words you will meet](/start#words-you-will-meet).

## A

**Acceptance check.** A concrete statement that a live run of the real software proves true or false, such as "a discount of 10% takes 10% off the total". A **plan** lists them; the **Verifier** runs them.

**Agent.** The AI coding client that executes work in your session. **Antigravity** (primary), **Pi**, and **Claude Code** are supported in full parity. Also used for a single delegated run, such as "a verifier agent".

**AGENTS.md.** The primary repository and global instructions file read by **Antigravity** (`~/.gemini/config/AGENTS.md`) and **Pi** (`~/.pi/agent/AGENTS.md`), and imported by **Claude Code** (`CLAUDE.md` via `@AGENTS.md`). Template projects seed `AGENTS.md` as the single source of truth.

**Antigravity.** The primary coding **agent** and **harness** for Komputa Practice (Antigravity CLI `agy`, Antigravity IDE, and Antigravity 2.0). Loads the native plugin in `adapters/antigravity/`, enforces **guards** alongside its Terminal Sandbox, and provides `invoke_subagent` (with `Workspace: "share"` for independent verifiers), `run_workflow`, `update_steps`, artifacts, and built-in slash workflows (`/plan`, `/grill-me`, `/goal`, `/learn`, `/compact`, `/schedule`). See [Set up your agent](/start/set-up).

**`@` import.** A line in an instructions file, such as `@~/Code/komputa-practice/rules/working-rules.md` or `@AGENTS.md`, that loads another file into context. Antigravity and Claude Code resolve `@` imports natively; the Pi adapter expands them (`adapters/pi/imports.ts`).

## B

**Brief.** A one-page Markdown file (`docs/brief.md`) capturing user outcome, done check, scope, key screens or commands, ranked risks, and PR sizing before implementation starts.

## C

**CI (continuous integration).** Automated jobs run by your **forge** on every pull request — including the **gate** and **Deslop** (`Duplicate code`). Merges wait for required CI jobs to pass on the head commit.

**CLAUDE.md.** The instructions file read by **Claude Code**. Global rules live in `~/.claude/CLAUDE.md`; in template projects, `CLAUDE.md` contains `@AGENTS.md` so **AGENTS.md** remains the single source of truth.

**Context window.** The total text a model processes on each turn. Long sessions fill it and become slower and costlier. See [Context economics](/explanation/context-economics).

**Copier.** The scaffolding and update tool that creates a repository from the **template** (`copier copy`) and merges template updates later (`copier update`). See [Start your own project](/guides/start-your-own-project).

## D

**Default taken.** A line an agent includes in its summary when it resolves a reversible ambiguity itself rather than stalling. It starts with `Default taken:` and names the alternative so the **operator** can reverse it easily.

**Deslop.** The `Duplicate code` CI job on template pull requests. It flags identical or near-identical code copies touching non-test lines and requires either sharing the logic or recording a reviewed decision in `.deslop-decisions`.

## E

**Enforcement matrix.** The lookup table (`docs/enforcement-matrix.md`) mapping every machine-enforced rule to the exact **guard**, prompt nudge, template check, or CI job that holds it. See [Enforcement matrix](/reference/enforcement).

**Environment file.** A YAML file stored outside any repo (for example `~/komputa-env.yml`, copied from `instances/example.yml`) holding answers shared across your repos (`vault_command`, `forge`, optional `pstack_plugin`) so **Copier** asks once.

## F

**Forced push.** `git push --force`, which overwrites remote history. `gates/block-dangerous-git.sh` refuses every forced push except a pinned `--force-with-lease=refs/heads/<branch>:<sha>` on a non-default branch.

**Forge.** The Git hosting service that holds your repos, issues, pull requests, and CI — GitHub (`gh`) or OneDev (`odev`). See [Forge vocabulary](/reference/conventions/forge-vocabulary).

## G

**Gate.** The repository quality-check script (`scripts/gate.sh`) run before commits (`--fast`) and pull requests (`--full`): formatting, linting, type checking, tests, version check, file-size warnings, and dependency vulnerability scans. Not the same as a **guard**.

**Guard.** A fail-closed PreToolUse script in `gates/` that runs before an agent executes a tool call and refuses unsafe actions (such as unpinned forced pushes, secret writes, credential reads, destructive deletes, or killing processes by name). An agent cannot bypass a guard. Loaded across Antigravity (`adapters/antigravity/`), Pi (`adapters/pi/`), and Claude Code (`~/.claude/hooks/`). See [Guards](/reference/guards).

## H

**Handoff.** A structured summary file written before a long session reaches its context budget so a fresh session can continue cleanly without replaying the full history.

**Harness.** The client runtime that drives the model, tools, and **guards**: **Antigravity**, **Pi**, or **Claude Code**. All three share the same working rules, skills, and guard scripts. See [Set up your agent](/start/set-up).

**Herdr.** A terminal manager (`hc`) for running visible multi-worker terminal builds in panes alongside [Operator Inbox](/guides/operator-inbox). See the [`herdr`](/reference/playbook-skills#herdr) skill.

## L

**Lead.** A session that coordinates **workers** or subagents and owns pull-request merges. A solo session acts as its own lead. See [Lead-only rules](/reference/lead-rules).

## M

**MCP server.** A Model Context Protocol server that exposes extra tools to an agent (such as design, database, or issue-tracker tools). Review and pin third-party MCP servers before enabling them.

**Merge commit.** The standard merge strategy (`--merge`, never squash), pinned to the verified green head commit SHA so late pushes cannot slip in unreviewed. See [Commits and pull requests](/reference/conventions/commits-and-pull-requests).

## O

**Operator.** You — the human directing the work, setting boundaries, and approving irreversible actions.

**Operator Inbox.** The lightweight, zero-server supervision toolkit replacing the archived **Sitrep Live** hub: the local Herdr inbox mod (`herdr/sitrep-live/`), pluggable alert webhooks (`scripts/alert-webhook.sh` + `scripts/last-reply.mjs`), and the on-demand `briefing` skill backed by `scripts/sitrep-brief.py`. See [Operator Inbox](/guides/operator-inbox).

**Owner.** The worker or session responsible for implementing one pull request from plan through green gate and report.

## P

**Pi.** An open-source coding **agent** ([pi.dev](https://pi.dev)) supported in full parity via the `adapters/pi/` extension. See [Set up your agent](/start/set-up).

**Plan.** A concise implementation plan — one paragraph per pull request stating tier, ranked risks, and **acceptance checks** — approved before coding begins (created with `/grill-me` or your client's native `/plan`).

**Playbook.** A scenario-based workflow generated from `process/playbooks.toml` (such as starting a new app or fixing a bug). See [Playbooks](/guides/playbooks).

**poteto-mode.** An optional third-party `pstack` workflow for Tier 2 and Tier 3 pull requests when `pstack_plugin` is enabled. Not required to run Komputa Practice.

**Program.** A planned piece of work delivered across one or more sequential pull requests. See [The life of a program](/explanation/life-of-a-program).

**Prompt nudge.** A lightweight, non-blocking prompt hint (`adapters/antigravity/nudge.mjs`, `adapters/pi/nudge.ts`, `gates/nudge-prompt.sh`) that suggests the matching **playbook** once per scenario using `adapters/pi/nudge-rules.json`.

**pstack.** An optional third-party pack of agent skills and playbooks. Komputa Practice works out of the box without it; projects that opt in via `pstack_plugin` use it for Tier 2 and Tier 3 PRs only (Tier 1 stays in-session).

**Pull request (PR).** A branch proposed for merge into the default branch (`main`), verified by CI and (for Tier 2/3) an independent **Verifier**.

## R

**Reviewer.** The verification role that tests built behaviour live and inspects the diff. For Tier 2 and Tier 3 changes, always an independent agent from the author. See [The six roles](/explanation/roles).

**Rule.** A written instruction in `rules/working-rules.md`, `AGENTS.md`, or a skill. Rules guide judgment calls; mechanical invariants belong higher in the quality funnel (types, lints, **gate**, or **guards**).

## S

**Sitrep Live.** Retired web hub archived at git tag `archive/sitrep-live-v0.7.6`. Replaced by the zero-server **Operator Inbox** ([Operator Inbox](/guides/operator-inbox)).

**Skill.** A directory under `skills/` containing a `SKILL.md` file with focused domain or house rules. See [Skills](/reference/skills) and [Skills by role](/reference/playbook-skills).

**Slash-only skill.** A skill marked `disable-model-invocation: true` so the agent runs it only when you invoke its slash command explicitly.

## T

**Template.** The Copier project template (`copier.yml` and `template/`) that gives every repo `scripts/gate.sh`, `.githooks`, CI pipelines, and `AGENTS.md`. See [Template questions](/reference/template-questions).

**Tenant.** An isolated data boundary owned by one customer or organisation. The template asks about tenants now and later so data isolation is designed in from commit one.

**Tier.** Risk-based process level chosen before planning: **1. Change** (in-session fix/refactor/docs), **2. Feature** (user-visible change with plan + independent verifier), **3. High risk** (security, money, private content, irrecoverable data, or shared production service — adds threat-model failure tests and cross-model adversarial review). See [The rules](/reference/rules).

## V

**`vault_command`.** An **environment file** answer naming your password manager CLI. Gate and CI error messages print it as a reminder; the template never executes it.

**Verifier.** An independent **Reviewer** agent (`invoke_subagent` with `Workspace: "share"` in Antigravity, `/verify` in Claude Code or Pi, or a `verifier` worker in Herdr) that runs **acceptance checks** live and inspects the diff.

## W

**Watcher.** `watcher/practice-watch` (driven by `watcher/watcherctl`), a systemd user timer that nudges idle watched Herdr sessions, triggers context handovers (capped at `WATCH_MAX_HANDOVERS`, default `3`; opt-in auto-adopt via `WATCH_AUTO_ADOPT`), and fires webhook alerts. See [Run a session overnight](/guides/overnight).

**Worker.** A delegated agent started by a **lead** — either a native Antigravity subagent (`invoke_subagent`) or a visible Herdr terminal (`owner`, `implementer`, `fixer`, `reviewer`).

**Worktree.** A secondary working directory attached to the same git repository on its own branch, keeping concurrent sessions isolated from each other's working tree.

**WSL (Windows Subsystem for Linux).** The Linux environment required on Windows workstations to run the shell-based **gate** and **guards**.
