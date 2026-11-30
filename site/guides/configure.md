---
title: Configuration and daily use
description: Every setting of the practice, links versus copies, keeping machines in step after a pull, giving a client a copy, and uninstalling.
sidebar:
  order: 6
---

This page lists each setting of the practice, where it lives, and how to keep your machine in step from day to day. Settings live on your machine or in each repo, never in the practice repo itself, so that the practice names nothing of your environment.

## Settings

| Setting | Where | What it controls |
|---|---|---|
| Rules import and operator line | `~/.gemini/config/AGENTS.md` (Antigravity), `~/.pi/agent/AGENTS.md` (Pi), `~/.claude/CLAUDE.md` (Claude Code) | Which rules every session loads, and whose word counts as the operator's |
| Guards and adapters | `~/.gemini/config/plugins/komputa-practice` (Antigravity), `~/.pi/agent/settings.json` (Pi), `~/.claude/settings.json` and `~/.claude/hooks/` (Claude Code) | Which PreToolUse guards run fail-closed before tool calls |
| `HOOK_SECRET_TOOL` | Your shell environment | The secret command that `block-secret-write.sh` names when it refuses a write |
| `KOMPUTA_STOP_CHECK` | Your shell environment (`1` to enable) | Opt-in Antigravity `Stop` check that prompts once to verify uncommitted edits in repos with `scripts/gate.sh` |
| The environment file | Your copy of `instances/example.yml`, outside any repo | The answers all your repos share: `vault_command` and `forge` |
| The template answers | `.copier-answers.yml` in each repo | The project's kind, languages, folders, gate budgets, and package feeds. See [Template questions](/reference/template-questions) |
| The watcher and alerts | `~/.config/practice-watch.env` | Idle time, nudges, context handover cap (`WATCH_MAX_HANDOVERS`, default `3`), opt-in adoption (`WATCH_AUTO_ADOPT=0`), and `WATCH_ALERT_CMD` (`scripts/alert-webhook.sh`). See [Run a session overnight](/guides/overnight) and [Operator Inbox](/guides/operator-inbox) |
| The worker templates | `~/.config/herdr-core/templates/` | The `owner`, `implementer`, `fixer`, and `reviewer` roles of Herdr workers |
| The model for each role (optional) | `~/.claude/pstack-models.md` or per-repo `.claude/models.md` | Which model each role runs when using role-based routing or optional pstack. See [Model selection](/explanation/model-selection) |
| The scrub denylist (`SCRUB_DENYLIST`) | `~/.config/komputa/public-denylist.txt` by default | Private items refused by `scripts/scrub-check.sh` in the practice repo. CI reads the same list from the `SCRUB_DENYLIST` repository secret |
| `DEPS_PR_TOKEN` | The `update-deps` environment (or repository secret) on each GitHub project | Fine-grained token with Contents and Pull requests read and write (never Workflows write) used by the weekly dependency refresh. Set with `scripts/set-deps-pr-token.sh` |
| `DOCS_SITE_URL` | The docs build environment | The address of this docs site |

## Links or copies

`scripts/install.sh` installs the practice using links wherever the agent supports them, and copies only where the agent requires copies.

| | Antigravity | Pi | Claude Code |
|---|---|---|---|
| Skills | Linked into `~/.gemini/config/skills/` and `~/.agents/skills/` | Linked into `~/.agents/skills/` | Linked into `~/.claude/skills/` |
| Rules | `@` import in `~/.gemini/config/AGENTS.md` | `@` import in `~/.pi/agent/AGENTS.md` | `@` import in `~/.claude/CLAUDE.md` |
| Guards | Plugin symlink to `adapters/antigravity/` | Extension path to `adapters/pi/` in `settings.json` | Copied into `~/.claude/hooks/` and registered in `settings.json` |
| After a `git pull` | Takes effect on next session | Takes effect on next session | Re-run `install.sh --agent claude --apply` when `gates/` changes |

On a machine without a clone of the practice, or with a tool that cannot follow `@` imports, copy the skills and paste `rules/working-rules.md` into your global instructions file, then refresh those copies after each update.

To manage skill links with [skillshare](https://github.com/runkids/skillshare) instead of `install.sh` symlinks:

```sh
for s in ~/Code/komputa-practice/skills/*/; do
  skillshare link -g "$s" --name "$(basename "$s")" --enable
done
skillshare sync -g
```

## Keep a machine in step after a pull

After each `git pull` of the practice repo:

1. Check every installed agent for drift:

   ```sh
   ~/Code/komputa-practice/gates/check-live.sh
   ```

   It checks Antigravity, Pi, and Claude Code in one run and skips any agent not installed on the machine. A line starting with `differs:` names what fell out of step.

2. Review the diff in git, then sync the affected agent (or all installed agents):

   ```sh
   ~/Code/komputa-practice/scripts/install.sh --agent antigravity --apply
   ~/Code/komputa-practice/scripts/install.sh --agent pi --apply
   ~/Code/komputa-practice/scripts/install.sh --agent claude --apply
   # or sync every supported agent at once:
   ~/Code/komputa-practice/scripts/install.sh --agent all --apply
   ```

   Omit `--apply` first for a dry run. Add `--nudge` on Claude Code to register the optional prompt-nudge hook.

3. If you use copies instead of links, recopy the updated skills and rules as well.

## Change the secret tool that a guard names

Set `HOOK_SECRET_TOOL` in the shell that starts your agent, for example in `~/.bashrc` or `~/.zshrc`:

```sh
export HOOK_SECRET_TOOL=<your secret command>
```

Without it, `block-secret-write.sh` prints `<secret-tool>` in its refusal message.

## Change a model

For Antigravity, pick the model in the Antigravity UI or CLI; subagents inherit your model unless specified. When using Herdr workers or optional pstack role routing, edit the role's line in `~/.claude/pstack-models.md` (or commit a per-repo `.claude/models.md` whose role line overrides the global sheet). See [Model selection](/explanation/model-selection).

## Change a template answer

Edit the answer in `.copier-answers.yml`, then run `copier update` inside the project repo so every file shaped by that answer updates cleanly:

```sh
uvx --exclude-newer "7 days" copier update --data-file ~/komputa-env.yml
```

A gate time budget rises only with a reason recorded in `gate_budget_reason`.

## Set up Operator Inbox

For day-to-day visibility across active sessions without running a server, see [Operator Inbox](/guides/operator-inbox). It combines three local primitives:

- **Herdr inbox mod** (`herdr/sitrep-live/`) for live waiting-pane awareness at your desk.
- **Alert webhook** (`scripts/alert-webhook.sh` + `scripts/last-reply.mjs`) for push notifications when an overnight or watched session blocks.
- **Morning digest** (`scripts/sitrep-brief.py`) for a deterministic Markdown summary of waiting terminals, open pull requests, and recent commits.

## Give a client a copy

The practice repo is designed to be shared safely. Every commit and pull request runs `scripts/scrub-check.sh`, which refuses local home paths, private IP addresses, email addresses, secret-tool invocations, internal forge URLs, API-key shapes, private hostnames, and every line in your external denylist.

1. Turn on the practice repo's git hooks:

   ```sh
   git -C ~/Code/komputa-practice config core.hooksPath .githooks
   ```

2. Create your private denylist at `~/.config/komputa/public-denylist.txt` (one private string per line), or point `SCRUB_DENYLIST` to another path.

3. Run the scrub check before sharing a copy:

   ```sh
   ~/Code/komputa-practice/scripts/scrub-check.sh
   ```

   It prints the file, line, and pattern kind without printing the matched secret. Replace any finding with a placeholder such as `<home>` or `<secret-tool>`. New binary files fail until reviewed and recorded in `.scrub-binary-ok`. Use `--range <base>..<head>` to scan a commit range as CI does.

   CI reads the denylist from the `SCRUB_DENYLIST` repository secret and fails if it is empty.

## Remove the practice

Run the uninstaller as a dry run first, then pass `--apply`:

```sh
~/Code/komputa-practice/scripts/install.sh --agent antigravity --uninstall --apply
# or --agent pi, --agent claude, or --agent all
```

It removes only the symlinks, rules import lines, and guard registrations created by the practice, leaving your own skills and settings untouched. If you installed the overnight watcher timer, also run:

```sh
~/Code/komputa-practice/watcher/watcherctl uninstall --apply
```

## Next steps

- [Set up your agent](/start/set-up): first-time install for Antigravity, Pi, and Claude Code.
- [Operator Inbox](/guides/operator-inbox): local Herdr inbox, alert webhooks, and morning brief.
- [Guards](/reference/guards): what each PreToolUse guard refuses.
- [Enforcement matrix](/reference/enforcement): every rule and the check that holds it.
