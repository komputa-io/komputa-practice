---
title: Repo layout
description: What each folder and file of the practice repo holds.
---

Each path in the practice repo, and what it holds.

| Path | Contents |
|------|----------|
| `copier.yml`, `template/` | The project template: a Copier template that starts a repo with the house standards and keeps it current (the gate, the build checks, the PR template, the seeded `CLAUDE.md`). Copier reads `copier.yml` from the repo root. |
| `standards/` | The template's own tests and Python project, and its README. It was the `project-standards` repo; its history is kept. |
| `instances/example.yml` | What an environment file holds: the answers your repos share that this repo must not (the secret command and the forge, `onedev` or `github`). Keep your own copy outside the repo. |
| `skills/house-*/` | The house rules for how code is shaped and run: `house-architecture`, the language skills (`house-dotnet`, `house-python`, `house-typescript`, `house-shell`), `house-otel` and `house-delivery`. Each rule holds with or without an agent framework. |
| `skills/standards-feedback/` | Turns review findings into changes to the house rules, or into a check in the template, so a mistake is fixed where it starts. |
| `skills/practice-help/` | Advises on a task: its tier, the playbook that fits, the skills for each step and the docs page to read. It starts no work. |
| `skills/herdr/SKILL.md` | The herdr skill: when to use a worker, how to brief, start, show, wait for, replace and clean up one. |
| `skills/herdr/assets/templates/` | `hc` worker templates: `owner`, `implementer`, `fixer` and `reviewer`. |
| `skills/herdr/assets/role-args.sh`, `operator-run.sh`, `compare-screens.sh`, `merge-on-green.sh`, `report-to.sh`, `stall-watch.sh` | Installed in `~/.config/herdr-core/`: `role-args` picks a worker's model from the model sheet; `operator-run '<command>'` opens a pane under the agent's own that shows a command, waits for Enter and runs it; `compare-screens <left> <right> <out dir>` writes headless full-page screenshots of two screens (URL, HTML file or mock-up image) and a side-by-side image at 390, 1440 and 2560 px; `merge-on-green <pr> <sha>` works on GitHub and OneDev: it refuses a SHA that is not the PR's head or the local `HEAD` (or a dirty tree), queues the merge, waits for the checks (and names a GitHub billing refusal), waits for the merge, then sends a merge-ready message to the address `report-to` prints (`--no-merge <pr> <sha> <msg file>` only waits, then sends the owner's code-ready message with the head SHA and check totals the helper read); `report-to` prints where a worker reports: its parent, or the fresh lead after a `practice-watch handover`; `stall-watch` is a lead's background command that exits naming a worker stuck on one status for over 5 minutes. |
| `scripts/tests/operator-run.test.sh`, `compare-screens.test.sh` | Tests of those two assets: `operator-run` with a stub `herdr-app`, `compare-screens` with the real tools (it skips when they are absent). |
| `archive/herdr/` | The scripts, systemd units and tests that ran unattended leads and workers, archived on 10 November 2026. No check covers them. `archive/README.md` has the detail. |
| `skills/herdr/evals/trigger.json` | Queries that must, and must not, trigger the skill. |
| `rules/working-rules.md` | Rules to copy into your global `~/.claude/CLAUDE.md`. |
| `rules/leadonly-rules.md` | Rules for a lead that starts workers. Not loaded by default. |
| `docs/model-selection.md` | How each agent's model is chosen: the role lines and the move-up rule. |
| `docs/quality-funnel.png` | The quality funnel picture. `docs/quality-funnel.html` is its source. |
| `scripts/program-scorecard.py` | Reads the merged pull requests of a repo from git and prints a scorecard: pull requests by kind, the lines each added, and the measures of "What success is". |
| `scripts/scheduled-failures.py` | Posts to Mattermost `#alerts` each failed scheduled OneDev job (Update dependencies, Deslop nightly, Secret scan nightly) that it has not reported before. Run it from a timer; it needs `ODEV_HOST`, `ODEV_TOKEN` and the `#alerts` webhook. |
| `docs/context-economics.md` | Where the tokens go when agents run as workers: what we measured on a real project, what we learned, and why the budget and wait rules say what they say. |
| `gates/block-secret-write.sh` | A Claude Code `PreToolUse` hook for Write and Edit (and Codex `apply_patch`). It refuses content that matches a secret pattern, and names the machine's secret tool from `HOOK_SECRET_TOOL`. |
| `gates/block-credential-read.sh` | A Claude Code `PreToolUse` hook for Read and Bash. It refuses reading a credential file (SSH keys, `.netrc`, `.env`, the Claude credentials); counts and key names pass. It also refuses a call to OneDev's `projects/<id>/setting` document, which holds every job secret in clear. |
| `gates/gates.test.sh` | Tests for the secret and credential hooks, with hostile payloads. |
| `gates/CONTRACT.md` | The contract each gate keeps: the tool-call payload on stdin, the exit codes, the environment it reads. An agent harness drives the same gates through a thin adapter (Claude Code: `gates/gates.json`; Pi: `adapters/pi/`). |
| `adapters/pi/` | The Pi adapter: a Pi extension (`index.ts`) that translates each Pi tool call into the contract payload and runs the same gate scripts (`dispatch.ts`), expands Claude Code's `@path` imports in Pi's context files (`imports.ts`), and adds the `bash_background` tool, Claude Code's `run_in_background` on Pi (`background.ts`), tells a session once when its context passes its budget (`budget.ts`: 300k tokens for a worker, `WATCH_CTX_K` for any other session), and shows one line when a prompt looks like a process scenario (`nudge.ts`, with the rules in `nudge-rules.json`, generated from `process/playbooks.toml`). `cli.ts`, `komputa-gates.test.sh`, `imports.test.sh`, `background.test.sh`, `budget.test.sh` and `nudge.test.sh` are its tests; `README.md` has the install. |
| `process/playbooks.toml` | The playbooks: for each kind of work its trigger words, tier and ordered steps. The source of the prompt nudge, the Playbooks pages and the pstack project playbooks. |
| `process/skills.toml` | For each skill a playbook names: its role, what it gives, how it works, when to use it and an example. The source of the Skills by role page. |
| `gates/gates.json` | The `PreToolUse` entries that register these hooks in `~/.claude/settings.json`, and the `UserPromptSubmit` entry of the prompt nudge. |
| `gates/nudge-prompt.sh` | The prompt nudge for Claude Code, a `UserPromptSubmit` hook. When a prompt looks like a process scenario, it shows one line with the playbook that fits, to you and to the agent. Advice only: it never blocks, and it runs the same code as the Pi nudge (`adapters/pi/nudge.ts`, `nudge-hook.ts`). `gates/nudge-prompt.test.sh` tests it. |
| `gates/check-live.sh` | Compares each hook that `~/.claude/settings.json` registers with its copy here, since the live hooks are plain copies. For Pi, checks that its settings load `adapters/pi` (or a copy named `komputa-adapter` that equals it) and its global context file imports the working rules. `gates/check-live.test.sh` tests the Pi checks. |
| `gates/block-dangerous-git.sh` | A Claude Code `PreToolUse` hook for Bash. It refuses destructive git commands, every forced push except a pinned lease, a remote branch delete that would lose commits, and a branch change in a checkout where another live agent terminal works. |
| `gates/block-dangerous-git.test.sh` | Tests for the hook. |
| `gates/block-destructive-delete.sh` | A Claude Code `PreToolUse` hook for Bash. It refuses deletes that cannot be undone: a forge repo, project or org, a wiki space, and a recursive `rm`, `find -delete`, `find -exec rm`, `rsync --delete`, `mv` to `/dev/null` or `rmtree` of another checkout, and any such delete whose target holds `$(`, a backtick or an unknown variable, a folder directly under home or another session's tmp folder, and any `rm` with an unquoted glob outside the checkout and the session folder. |
| `gates/block-destructive-delete.test.sh` | Tests for the delete hook, with its hostile inputs. |
| `gates/block-branch-name.sh` | A Claude Code `PreToolUse` hook for Bash. It refuses a git command that makes or renames a branch whose name is not `<kind>/<name>`, so pull requests can be counted by kind, or a feat or fix branch with no issue number first, so a pull request links to its issue. CI runs it on each pull request's branch. |
| `gates/block-branch-name.test.sh` | Tests for the branch-name hook. |
| `gates/block-issue-estimate.sh` | A Claude Code `PreToolUse` hook for Bash. It refuses `gh issue create` and `odev issue create` whose body has no `Estimate: <size> (<low>–<high>).` line, so Sitrep Live can forecast from sizes. An issue labelled `needs-triage` and a body the hook cannot read pass. |
| `gates/block-issue-estimate.test.sh` | Tests for the estimate hook. |
| `gates/block-container-root-mount.sh` | A Claude Code `PreToolUse` hook for Bash. It refuses `docker run`, `docker compose run` and `podman run` that bind-mount a host path (`-v` or `--mount type=bind`) and set no `--user`, because the container then leaves root-owned files on the host. Named volumes, `docker exec` and `docker build` pass. |
| `gates/block-container-root-mount.test.sh` | Tests for the container hook. |
| `gates/block-name-kill.sh` | A Claude Code `PreToolUse` hook for Bash, in every session. It refuses `pkill`, `killall` and a `kill` fed by `pgrep` or `pidof`, so a session kills only the PID it started. `pkill -P <pid>` and `kill <pid>` pass. |
| `gates/block-name-kill.test.sh` | Tests for the name-kill hook. |
| `gates/block-operator-screen.sh` | A Claude Code `PreToolUse` hook for Bash and the `claude-in-chrome` tools. In a worker only (an `hc` terminal started from a template or by a parent, as `hc get` on its own address shows), it refuses commands that open the operator's browser, a browser without `--headless`, and every `claude-in-chrome` tool. |
| `gates/block-operator-screen.test.sh` | Tests for the hook. |
| `gates/block-foreground-wait.sh` | A Claude Code `PreToolUse` hook for Bash. In a worker only, it refuses a call that is not a background command and runs `gh pr checks --watch`, `gh run watch`, `watch`, `odev pr checks --wait`, `merge-on-green`, `hc wait` or a `sleep` over 10 s, also inside a loop, `{ }` or `bash -c`. It also refuses an `until` or `while` loop that sleeps with no `timeout` command, even in the background, and that check acts in every session, a lead and its subagents too. |
| `gates/block-foreground-wait.test.sh` | Tests for the hook. |
| `gates/block-test-weakening.sh` | A Claude Code `PreToolUse` hook for Write and Edit. It refuses an edit that deletes or weakens a test (`block-test-weakening.py` holds the logic). |
| `gates/block-test-weakening.test.sh` | Tests for the hook. |
| `watcher/practice-watch` | The one watcher: a pass that puts each top-level agent session in `hc` on the watch unless it is labelled `watch=off`, then, for each session labelled `watch=on`, nudges one gone idle and alerts once on one blocked, out of nudges or ended. `site/explanation/the-watcher.md` explains it. |
| `watcher/watcherctl` | Installs, removes, switches on and off the watcher's systemd user timer (`install`, `uninstall`, `enable`, `disable`, `status`). `install` also turns on linger, so the timer runs after logout. |
| `watcher/practice-watch.test.sh` | Tests for both, against stub `hc` and `systemctl`. |
| `scripts/check.sh` | Runs every check in this repo. CI (the `check` job in `.onedev-buildspec.yml`) runs the same command, with actionlint over the one GitHub workflow. |
| `scripts/install.sh` | Installs the practice for Pi or Claude Code: links the skills, imports the working rules, loads the guards. A dry run unless `--apply`. `scripts/tests/install.test.sh` tests it in a throwaway home. |
| `scripts/scrub-check.sh` | The check that keeps private items out of this repo. |
| `scripts/publish-mirror.sh` | Copies the shareable practice to the public mirror, one snapshot commit for each `v*` tag, from the paths in `.mirror-paths` (images only by hash, in `.mirror-binaries`). Dry run by default; the OneDev job `Publish mirror` runs it with `--apply` on a new tag. |
| `site/` | The pages of the docs site. `scripts/docs-prepare.mjs` adds the imported repo files and the generated reference pages, and nothing else is published. |
| `blume.config.ts`, `theme.css`, `public/` | The docs site's config, its brand colours and fonts, and its logo and favicon. |
| `wrangler.jsonc`, `.github/workflows/docs-deploy.yml` | The Cloudflare Worker that serves `docs.komputa.io`, and the job that deploys it from the private GitHub copy. `.onedev-buildspec.yml` holds the `Docs sync` job that updates that copy on each push to `main`, and the pull request jobs (`check`, `Duplicate code`, `template`, `docs`) and the `Deslop nightly` job. |
| `scripts/docs-prepare.mjs`, `scripts/docs-reference.sh`, `scripts/docs-smoke.mjs`, `scripts/docs-figures.py` | The docs build: the content folder and generated pages, the hooks page, the smoke check, and the light and dark diagram PNGs. |

## Next steps

- [How it fits](/explanation/how-it-fits): what belongs in the practice, a project and your environment.
- [Contribute to the practice](/guides/contribute): how to change each part.
