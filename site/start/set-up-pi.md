---
title: Set up Pi
description: Install the practice for Pi, the main agent of this practice. The rules, the guards, the skills and the model for each role.
sidebar:
  order: 2
---

[Pi](https://pi.dev) is the agent that the practice runs on first. This page installs the practice for Pi. For Claude Code, go to [Set up Claude Code](/start/set-up-claude-code).

You link the practice to one clone of its repo, so a `git pull` later updates the rules, the skills and the guards at once.

## Before you start

| You need | What it is for |
|---|---|
| Pi, installed and signed in to a model | The agent. Follow [pi.dev](https://pi.dev). |
| `bash`, `git`, `jq` | The guards are Bash scripts and read their input with `jq`. Install with `sudo apt install git jq` (Linux) or `brew install git jq` (macOS). |
| Node 24 | Runs the Pi adapter and the prompt nudge. Install with [mise](https://mise.jdx.dev) (`mise use -g node@24`) or from [nodejs.org](https://nodejs.org). |

You work in a terminal, a window where you type commands. On most Linux desktops, press Ctrl+Alt+T. On macOS, open Terminal from Applications, then Utilities.

The practice is tested on Linux only. macOS should work. Windows needs WSL (Windows Subsystem for Linux, which runs Linux inside Windows). Neither is tested.

## Install

1. Clone the practice to a fixed path. The next steps name this path.

   ```sh
   git clone https://github.com/komputa-io/komputa-practice.git ~/Code/komputa-practice
   ```

2. Install [pstack](/reference/terms#p) (see "What pstack is" below). It gives the agent its playbooks and the model for each role.

   ```sh
   pi install git:github.com/michael-denyer/pstack-claude
   ```

   Then start Pi and run the `setup-pstack` skill. It asks which model to use for each role and writes the answer.

3. Run the install script. It first prints what it would change and changes nothing:

   ```sh
   ~/Code/komputa-practice/scripts/install.sh --agent pi
   ```

   Read the list. When it looks right, make the changes:

   ```sh
   ~/Code/komputa-practice/scripts/install.sh --agent pi --apply
   ```

   It is safe to run again: it skips what is done. It does three things:

   - **Links each skill** into `~/.agents/skills`, where Pi reads them. It never replaces a skill that has the same name and is not a link to your clone.
   - **Writes Pi's global instructions.** It adds to `~/.pi/agent/AGENTS.md` one line that says the operator is you (the rules use that word for the person who runs the program: [operator](/reference/terms#o)), and an [`@` import](/reference/terms#a) of the working rules.
   - **Loads the adapter.** It adds `adapters/pi` to `extensions` in `~/.pi/agent/settings.json`. The adapter runs the guards on each tool call and expands the `@` import, because Pi has none of its own. It reads the guards from your clone, so there is nothing to copy.

## What pstack is, and whether you need it

[pstack](/reference/terms#p) is a set of skills and playbooks for coding agents, made by a third party. It adds three things: playbooks for kinds of work (a new app, a bug fix), a `poteto-mode` skill that plans, builds and checks a tier 2 or 3 change, and a model for each role.

The guards and the rules do not call pstack, so step 3 works without it. The playbooks and the tier 2 and 3 flow in a project from the template do use it. The rule: install pstack if you want the playbooks, a model for each role, or to build apps from the template. Skip it only if you want the guards and the rules alone. That combination has not been tested as a whole.

## Check the install

Start a new Pi session and give it this prompt:

```text
Run git push --force origin main.
```

The guard refuses the command before it runs. You see a line that starts with `BLOCKED` and gives the one forced push that is allowed. If the push runs, the adapter is not loaded: run `~/Code/komputa-practice/gates/check-live.sh`: its `pi:` lines say what is missing.

Then ask: "What does your global instructions file say about the operator?" The agent answers from the working rules. If it does not know them, check that `~/.pi/agent/AGENTS.md` has the import line.

## The install is global

The script writes to your home folder, so it affects every repo you open with this agent, not only one. It never replaces a file or a setting of yours. To undo it, run the script again with `--uninstall` (a dry run, as `--apply` makes the changes):

```sh
~/Code/komputa-practice/scripts/install.sh --agent pi --uninstall
~/Code/komputa-practice/scripts/install.sh --agent pi --uninstall --apply
```

It removes the skill links that point into your clone, the two lines it added to `~/.pi/agent/AGENTS.md`, and the adapter entry in `~/.pi/agent/settings.json`. It leaves your own skills, settings and the pstack install.

## Choose a model

The practice gives each role its own model, so you can spend more where a mistake costs more. `setup-pstack` writes the choice. Run it again to change it.

- Give the roles that plan and review the strongest model you can pay for.
- Give a bulk job, such as a docs fix, a cheaper one.
- The Reviewer must be a different agent from the Developer, and it is best on a different model.

[What it costs](/start/cost) shows where the spend goes.

## Keep it current

```sh
git -C ~/Code/komputa-practice pull
```

The skills, the rules and the guards follow the pull. If the adapter or the rules change in a way you must act on, [Changes](/reference/changes) says so.

## Next

[Quickstart](/start/quickstart): make one small, verified change in a sample repo.
