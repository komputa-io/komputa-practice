---
title: Set up Claude Code
description: Install the practice for Claude Code. The rules, the guards, the skills and the model for each role.
sidebar:
  order: 3
---

[Claude Code](https://docs.claude.com/en/docs/claude-code) runs the practice as well as Pi does. This page installs the practice for it. For Pi, go to [Set up Pi](/start/set-up-pi).

You link the practice to one clone of its repo, so a `git pull` later updates the rules and the skills at once.

## Before you start

| You need | What it is for |
|---|---|
| Claude Code, installed and signed in | The agent. |
| `bash`, `git`, `jq` | The guards are Bash scripts and read their input with `jq`. Install with `sudo apt install git jq` (Linux) or `brew install git jq` (macOS). |
| Node 24 (optional) | Runs the prompt nudge. Install with [mise](https://mise.jdx.dev) (`mise use -g node@24`) or from [nodejs.org](https://nodejs.org). |

You work in a terminal, a window where you type commands. On most Linux desktops, press Ctrl+Alt+T. On macOS, open Terminal from Applications, then Utilities.

The practice is tested on Linux only. macOS should work. Windows needs WSL (Windows Subsystem for Linux, which runs Linux inside Windows). Neither is tested.

## Install

1. Clone the practice to a fixed path. The next steps name this path.

   ```sh
   git clone https://github.com/komputa-io/komputa-practice.git ~/Code/komputa-practice
   ```

2. Install [pstack](/reference/terms#p) (see "What pstack is" below). In Claude Code, run these two commands (from the README of the [Claude Code port](https://github.com/michael-denyer/pstack-claude)):

   ```text
   /plugin marketplace add michael-denyer/pstack-claude
   /plugin install pstack@pstack-claude
   ```

   Then run this:

   ```text
   /pstack:setup-pstack
   ```

   It writes `~/.claude/pstack-models.md`, which sets the model for each role.

3. Run the install script. It first prints what it would change and changes nothing:

   ```sh
   ~/Code/komputa-practice/scripts/install.sh --agent claude
   ```

   Read the list. When it looks right, make the changes:

   ```sh
   ~/Code/komputa-practice/scripts/install.sh --agent claude --apply
   ```

   It is safe to run again: it skips what is done. It does four things:

   - **Links each skill** into `~/.claude/skills`. It never replaces a skill that has the same name and is not a link to your clone.
   - **Writes your global `CLAUDE.md`.** It adds one line that says the operator is you (the rules use that word for the person who runs the program), and an [`@` import](/reference/terms#a) of the working rules. [`CLAUDE.md`](/reference/terms#c) is the file that Claude Code reads at the start of every session.
   - **Copies the guard hooks** to `~/.claude/hooks`. They are copies, not links, so a later run refreshes them after a `git pull`.
   - **Registers the hooks** in `~/.claude/settings.json`. It adds only the entries that are missing, and it keeps every other setting you have.

   Optional: add `--nudge` to both commands for the prompt nudge. When a prompt looks like one of the [playbooks](/guides/playbooks), it shows one line with the playbook that fits, to you and to the agent. It is advice and never blocks a prompt; type `skip` to turn it off for the session. It reads the rules from your checkout (`KOMPUTA_PRACTICE_DIR`, default `~/Code/komputa-practice`) and needs Node 24.

## What pstack is, and whether you need it

[pstack](/reference/terms#p) is a set of skills and playbooks for coding agents, made by a third party. It adds three things: playbooks for kinds of work (a new app, a bug fix), a `poteto-mode` skill that plans, builds and checks a tier 2 or 3 change, and a model for each role.

The guards and the rules do not call pstack, so step 3 works without it. The playbooks and the tier 2 and 3 flow in a project from the template do use it. pstack comes from one person's GitHub account, and a plugin runs with the permissions of your agent. Treat it as a dependency: read the plugin before its first run (`/plugin marketplace add` fetches it, and `/plugin install` turns it on), and note the version that `claude plugin list` shows. Update it on purpose, not by accident.

The rule: install pstack if you want the playbooks, a model for each role, or to build apps from the template. Skip it only if you want the guards and the rules alone. That combination has not been tested as a whole.

## Check the install

1. Check that each registered hook matches its copy in the repo:

   ```sh
   ~/Code/komputa-practice/gates/check-live.sh
   ```

   You see one line for each of the eleven hooks (twelve with the prompt nudge), and the exit code is 0:

   ```text
   in step: block-branch-name.sh
   in step: block-container-root-mount.sh
   in step: block-credential-read.sh
   in step: block-dangerous-git.sh
   in step: block-destructive-delete.sh
   in step: block-foreground-wait.sh
   in step: block-issue-estimate.sh
   in step: block-name-kill.sh
   in step: block-operator-screen.sh
   in step: block-secret-write.sh
   in step: block-test-weakening.sh
   ```

2. Check that a hook refuses what it must. Send the git hook a forced push:

   ```sh
   jq -nc '{tool_name:"Bash",tool_input:{command:"git push --force origin main"}}' \
     | ~/.claude/hooks/block-dangerous-git.sh; echo "exit $?"
   ```

   The hook prints a line that starts with `BLOCKED:` and gives the one forced push it allows. The exit code is 2.

3. Check that a skill links back to your clone:

   ```sh
   readlink -f ~/.claude/skills/house-python/SKILL.md
   ```

   The path is inside `~/Code/komputa-practice`.

## The install is global

The script writes to your home folder, so it affects every repo you open with this agent, not only one. It never replaces a file or a setting of yours. To undo it, run the script again with `--uninstall` (a dry run, as `--apply` makes the changes):

```sh
~/Code/komputa-practice/scripts/install.sh --agent claude --uninstall
~/Code/komputa-practice/scripts/install.sh --agent claude --uninstall --apply
```

It removes the skill links that point into your clone, the two lines it added to `~/.claude/CLAUDE.md`, the hook copies, and the hook entries in `~/.claude/settings.json`. It leaves your own skills, settings and hooks, and the pstack install.

## Also run Pi (optional)

Pi runs the same guards and the same rules through the adapter in `adapters/pi`. Follow [Set up Pi](/start/set-up-pi). If you already did this page, you can give Pi your instructions file instead of a second one: `ln -s ~/.claude/CLAUDE.md ~/.pi/agent/AGENTS.md`, before you run the script for Pi.

## Choose a model

`/pstack:setup-pstack` sets the model for each role. Run it again to change it. Give the roles that plan and review the strongest model you can pay for, and a bulk job a cheaper one. The Reviewer should be a different model from the Developer. [What it costs](/start/cost) shows where the spend goes.

## Next

[Quickstart](/start/quickstart): make one small, verified change in a sample repo.
