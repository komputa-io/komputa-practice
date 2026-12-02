---
title: FAQ
description: Direct answers to common questions about agents, guards, gates, security, languages, and team adoption.
sidebar:
  order: 5
---

## Which agent should I use?

**Antigravity** is the primary client for Komputa Practice: it ships a native plugin (`adapters/antigravity/`), built-in Terminal Sandbox isolation, native subagents, and built-in workflows (`/grill-me`, `/plan`, `/goal`, `/learn`, `/schedule`). **Pi** (`adapters/pi/`) and **Claude Code** (`gates/gates.json`) are supported in full parity — `scripts/install.sh` installs the exact same deterministic guards, working rules, and four workflow commands (`/grill-me`, `/goal`, `/verify`, `/learn`) so teams run the same process regardless of client. For Windows 10/11 or drop-in workshops without WSL, see [Practice Lite](/guides/practice-lite). See [Set up your agent](/start/set-up).

## Do I need Herdr?

No. [Herdr](/reference/terms#h) is optional — use it only when you want to watch multiple parallel worker terminals side by side. A single Antigravity, Pi, or Claude Code session (including native subagents) needs none of it. See [The life of a program](/explanation/life-of-a-program).

## Does it work with other coding agents?

Yes. Every house skill follows the open Agent Skills specification (`SKILL.md`), repository instructions live in standard `AGENTS.md`, the four portable workflow commands (`/grill-me`, `/goal`, `/verify`, `/learn`) live in `starter/practice-lite/.claude/commands/` (copy or link them into `~/.codex/prompts/` for Codex), and the repo gate (`scripts/gate.sh`) and `.githooks/pre-commit` are plain Bash scripts that enforce standards regardless of which tool wrote the code. PreToolUse guard adapters are provided out of the box for Antigravity, Pi, and Claude Code.

## When is an independent verifier skipped?

Tier 1 changes (documentation updates, internal refactors, or small isolated fixes with no user-visible behaviour change) run the full deterministic gate and human/lead diff review without spawning a separate verifier agent. Tier 2 (features and behaviour changes) and Tier 3 (security, billing, auth, irreversible migrations) require independent verification. See [Build a change](/guides/build-a-change).

## A guard blocked a command I needed. What do I do?

Read the `BLOCKED:` line — every guard explains why it refused and names the safe alternative (for example, `git push --force-with-lease=<branch>:<sha>` instead of `git push --force`, or `kill <pid>` instead of `pkill`). Never disable a guard globally; if a guard has a genuine false positive, open a PR updating the guard with a regression test. See [Guards reference](/reference/guards).

## Can I adopt the practice on an existing codebase without tests?

Yes. Run `copier copy` on a feature branch to seed the gate and CI without overwriting existing project files, fold any existing check scripts into `scripts/gate.local.sh`, and build test coverage incrementally around high-risk domain rules and happy paths. See [Bring the practice to an existing codebase](/guides/existing-codebase).

## How do I update my setup after `git pull`?

Re-run the installer for your client and check for drift:

```sh
git -C ~/Code/komputa-practice pull
scripts/install.sh --agent antigravity --apply
gates/check-live.sh
```

See [Configuration](/guides/configure) for details.

## Which languages are supported?

Bundled house skills cover **C# / .NET**, **Python**, **TypeScript / React / Next.js**, and **Bash / PowerShell**, plus language-neutral skills for **architecture**, **OpenTelemetry & resilience**, and **CI/CD delivery**. The Copier project template supports **Python**, **TypeScript**, **.NET**, **Rust**, and **Shell** (including multi-language subfolder repos).

## Can the agent merge or deploy without asking?

You control merge and deploy policy at two levels:

- **Per session:** tell the agent *"Do not merge. Open the pull request and stop."* or *"Merge, but do not deploy."*
- **Per repository:** add `Do not merge or deploy without my say.` to `AGENTS.md`, and enforce required approvals in your forge's branch protection rules.

## What if a check fails or an agent stalls?

A failing gate is expected during iteration — the agent reads the error and fixes it. If the same check fails twice, pause and ask the agent to diagnose the root cause before writing more code. Every merge is a clean merge commit (never squashed), so any bad merge reverts cleanly with `git revert -m 1 <merge-commit>`.

## Can my agent search these docs?

Yes. `docs.komputa.io` exposes a live MCP server at `https://docs.komputa.io/mcp` (and `/llms.txt` for static index discovery):

- **Antigravity:** add `https://docs.komputa.io/mcp` in your MCP settings.
- **Pi:** add `"komputa-docs": { "url": "https://docs.komputa.io/mcp" }` under `mcpServers` in `~/.pi/agent/mcp.json`.
- **Claude Code:** run `claude mcp add --transport http komputa-docs https://docs.komputa.io/mcp`.

The `practice-help` skill uses this endpoint to recommend tiers, playbooks, and skills.

## Next steps

- [Set up your agent](/start/set-up)
- [Quickstart](/start/quickstart)
- [Guides](/guides)
