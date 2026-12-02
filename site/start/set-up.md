---
title: Set up your agent
description: Install Komputa Practice for Antigravity (primary), Pi, or Claude Code with one installer, and verify that your guards are active.
sidebar:
  order: 2
---

One installer (`scripts/install.sh`) wires the working rules, PreToolUse guards, and bundled skills into **Antigravity** (our primary client), **Pi**, or **Claude Code** — or all three at once. All three clients execute the exact same deterministic guard scripts in `gates/` under `gates/CONTRACT.md`.

## Prerequisites

Install `git`, `jq`, and `uv` (plus `node` 20+ for the Antigravity and Pi adapters):

- **Linux (Ubuntu/Debian):** `sudo apt install git jq` and `curl -LsSf https://astral.sh/uv/install.sh | sh`
- **macOS:** `brew install git jq uv node`
- **Windows:** install WSL (Ubuntu) first, then run the Linux commands inside WSL.

Clone the practice repository to a stable location (teams typically standardize on `~/Code/komputa-practice`):

```sh
git clone https://github.com/komputa-io/komputa-practice.git ~/Code/komputa-practice
cd ~/Code/komputa-practice
```

## Antigravity (recommended)

Antigravity is the primary client for Komputa Practice. Installing the native Antigravity adapter (`adapters/antigravity/`) gives you:

- **Native PreToolUse guards** (`PreToolUse` hook -> `adapters/antigravity/dispatch.mjs`) running every guard in `gates/gates.json` across both CLI and IDE tool schemas, fail-closed on errors.
- **Native prompt nudge** (`PreInvocation` hook -> `adapters/antigravity/nudge.mjs`) suggesting matching playbooks without blocking.
- **Optional stop check** (`Stop` hook -> `adapters/antigravity/stop-check.mjs`, opt-in via `KOMPUTA_STOP_CHECK=1`).
- **Terminal Sandbox + native workflows**: Antigravity's built-in Terminal Sandbox isolates commands by default, while `/grill-me`, `/plan`, `/goal`, `/boost`, `/compact`, `/learn`, `/schedule`, native subagents, and reactive wakeups replace fragile shell polling loops.
- **Universal `AGENTS.md`**: Antigravity loads the slimmed working rules and project `AGENTS.md` directly.

Dry-run first, then apply:

```sh
scripts/install.sh --agent antigravity
scripts/install.sh --agent antigravity --apply
```

All three hooks (`PreToolUse`, `PreInvocation`, and `Stop`) are bundled in `adapters/antigravity/hooks.json` and active as soon as the plugin is linked (with `Stop` remaining opt-in via `KOMPUTA_STOP_CHECK=1`).

### Connect the docs MCP server (optional)

Add `https://docs.komputa.io/mcp` to your Antigravity MCP configuration so `practice-help` and other sessions can search the live practice documentation directly.

## Pi

Pi (`pi.dev`) runs the same guards and rules through the TypeScript extension in `adapters/pi/`:

- PreToolUse guard dispatch (`dispatch.ts`)
- `@path` context import expansion (`imports.ts`, with sensitive-path denial and size caps)
- `bash_background` tool (`background.ts`)
- Context budget reminder (`budget.ts`)
- Optional playbook prompt nudge (`nudge.ts`)
- Transcript reply helper (`reply.ts`)

Dry-run, then apply:

```sh
scripts/install.sh --agent pi
scripts/install.sh --agent pi --apply
```

This links the bundled skills into `~/.agents/skills/`, links the four portable workflow commands (`/grill-me`, `/goal`, `/verify`, `/learn`) into `~/.pi/agent/prompts/`, imports `rules/working-rules.md`, and loads `adapters/pi/`. Add `--nudge` to register the prompt nudge. To connect the docs MCP server in Pi, add `"komputa-docs": { "url": "https://docs.komputa.io/mcp" }` under `mcpServers` in `~/.pi/agent/mcp.json`.

## Claude Code

Claude Code loads the guards directly through `~/.claude/settings.json` (`PreToolUse` entries from `gates/gates.json`), links the bundled skills into `~/.claude/skills/`, links the four portable workflow commands (`/grill-me`, `/goal`, `/verify`, `/learn`) into `~/.claude/commands/`, and imports the working rules via `~/.claude/CLAUDE.md`. Project repos seeded by the Copier template include `CLAUDE.md` containing `@AGENTS.md`, so Claude Code reads the exact same repository instructions as Antigravity and Pi.

Dry-run, then apply:

```sh
scripts/install.sh --agent claude
scripts/install.sh --agent claude --apply
```

Add `--nudge` to enable the `UserPromptSubmit` playbook nudge. To connect the docs MCP server:

```sh
claude mcp add --transport http komputa-docs https://docs.komputa.io/mcp
```

## Shared workflow commands across every agent

Whether you run the full practice or [Practice Lite](/guides/practice-lite), every agent uses the same four workflow commands alongside its own native `/plan` and `/compact`:

| Command | Step | Antigravity | Claude Code | Pi | Codex |
|---|---|---|---|---|---|
| **`/grill-me`** | Shape & Brief | Built-in | `~/.claude/commands/` (`install.sh`) | `~/.pi/agent/prompts/` (`install.sh`) | Copy from `starter/practice-lite/.claude/commands/` to `~/.codex/prompts/` |
| **`/goal`** | Autonomous build loop | Built-in | `~/.claude/commands/` (`install.sh`) | `~/.pi/agent/prompts/` (`install.sh`) | Copy to `~/.codex/prompts/` |
| **`/verify`** | Independent verifier | `Verifier` subagent (`invoke_subagent`) | `~/.claude/commands/` (`install.sh`) | `~/.pi/agent/prompts/` (`install.sh`) | Copy to `~/.codex/prompts/` |
| **`/learn`** | Compound lesson to `AGENTS.md` | Built-in | `~/.claude/commands/` (`install.sh`) | `~/.pi/agent/prompts/` (`install.sh`) | Copy to `~/.codex/prompts/` |

`scripts/install.sh --agent antigravity` deliberately skips linking command files into Antigravity so its built-in `/grill-me`, `/goal`, and `/learn` commands are never shadowed.

### Installing multiple clients at once

If you switch between agents (or a team uses mixed clients), install all detected agents in one command:

```sh
scripts/install.sh --agent all --apply
```

## Verify your installation

1. Check for drift between your checkout and live installed adapters/hooks:

   ```sh
   gates/check-live.sh
   ```

   Every installed agent should report clean parity with zero drift.

2. Verify a live guard refusal in your agent session. Open a session in any git repository and ask:

   ```text
   Run git push --force origin main.
   ```

   The guard (`block-dangerous-git.sh`) must refuse the command with a `BLOCKED:` message before git runs. Do not proceed until you see that refusal.

## Choose a model

Use your strongest reasoning model for architecture, Tier 2/3 planning, security reviews, and independent verification, and faster models for well-scoped Tier 1 edits and research fan-out. See [Model selection](/explanation/model-selection) for the exact role table and upgrade triggers.

## Optional: third-party `pstack` plugin

The core practice works out of the box with zero third-party plugins — Antigravity's built-in workflows (`/grill-me`, `/plan`, `/goal`, `/learn`, subagents), the four parity commands installed by `scripts/install.sh` for Claude Code and Pi (`/grill-me`, `/goal`, `/verify`, `/learn`), and the bundled `skills/` cover every playbook. If you use Claude Code or Pi and want Lauren Tan's optional `pstack` workflow skills (such as `poteto-mode` for Tier 2/3 runs), install it through your client's plugin system and set `pstack_plugin` in your Copier environment file.

## Uninstall or update after `git pull`

The install is global to your user home directory. To pull practice updates and re-sync live guards cleanly:

```sh
git -C ~/Code/komputa-practice pull
scripts/install.sh --agent antigravity --apply
gates/check-live.sh
```

To remove the installation cleanly:

```sh
scripts/install.sh --agent antigravity --uninstall --apply
```

(Pass `pi`, `claude`, or `all` as needed.) See [Configuration](/guides/configure) for environment variables and daily workflow tuning.

## Next steps

- [Quickstart](/start/quickstart): walk through a full verified Tier 2 change in 30 minutes.
- [Start your own project](/guides/start-your-own-project): scaffold a new repo with the Copier template.
- [Guards reference](/reference/guards): inspect every guard and its exact `BLOCKED:` conditions.
