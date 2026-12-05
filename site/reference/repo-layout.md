---
title: Repo layout
description: What each folder and file of the practice repo holds.
---

Each path in the `komputa-practice` repository and what it owns.

| Path | Contents |
|---|---|
| `AGENTS.md`, `CLAUDE.md` | Repository-specific instructions for working inside `komputa-practice`. `AGENTS.md` is the single source of truth; `CLAUDE.md` imports `@AGENTS.md`. |
| `copier.yml`, `template/` | The Copier project template: scaffolds a repo with the quality gate (`scripts/gate.sh`), `.githooks`, CI workflows, PR template, and seeded `AGENTS.md` (with `CLAUDE.md` importing `@AGENTS.md`), and keeps managed files up to date via `copier update`. |
| `standards/` | Automated test suite for the Copier template (`cd standards && uv run --locked pytest`). |
| `instances/example.yml` | Example environment file for shared answers (`vault_command`, `forge`, optional `pstack_plugin`). Keep your populated copy outside any repo. |
| `rules/working-rules.md` | Working rules for every agent session across Antigravity, Pi, and Claude Code. Imported into global agent config by `scripts/install.sh`. |
| `rules/leadonly-rules.md` | Extra rules for a lead session orchestrating external Herdr workers. Loaded only when spawning workers. |
| `docs/enforcement-matrix.md` | Authoritative matrix mapping every machine-enforced rule to the guard, nudge, template check, or CI job that holds it ([Enforcement matrix](/reference/enforcement)). |
| `docs/operator-inbox.md` | Guide to the lightweight, zero-server Operator Inbox replacement for the archived Sitrep Live hub ([Operator Inbox](/guides/operator-inbox)). |
| `docs/model-selection.md` | How models are chosen per role and when to move up ([Model selection](/explanation/model-selection)). |
| `docs/context-economics.md` | Measurements and rationale behind context caps and handoff limits ([Context economics](/explanation/context-economics)). |
| `docs/release.md` | Canary checks and release tagging workflow (`scripts/release.sh`). |
| `docs/*.html`, `docs/*.png` | HTML diagram sources and rendered light/dark PNG figures (`quality-funnel`, `how-it-fits`, `life-of-a-program`, `roles`). |
| `skills/house-*/` | Bundled house coding and operations skills: `house-architecture`, `house-dotnet`, `house-python`, `house-typescript`, `house-shell`, `house-otel`, and `house-delivery`. |
| `skills/standards-feedback/` | Classifies recurring PR review findings into repo fixes, house rules, template checks, or guards. |
| `skills/practice-help/` | Advises on tier, matching playbook, skills, and docs for a piece of work without starting edits. |
| `skills/briefing/` | On-demand, read-only operator briefing across active agent sessions, Herdr panes, commits, open PRs, and alerts (replaces the retired Sitrep skill). |
| `skills/handover/` | Clean session rollover: writes an evidence-labelled handoff file in `docs/handoffs/` and starts a fresh session via `practice-watch handover` (in Herdr) or a ready-to-paste starter prompt. |
| `skills/herdr/` | Herdr multi-worker skill, `hc` worker templates (`owner`, `implementer`, `fixer`, `reviewer`), trigger evals, and helper scripts (`role-args.sh`, `operator-run.sh`, `compare-screens.sh`, `merge-on-green.sh`, `report-to.sh`, `stall-watch.sh`). |
| `adapters/antigravity/` | Primary native Antigravity plugin: `plugin.json`, root `hooks.json`, `dispatch.mjs` (runs `gates/` fail-closed on Antigravity `PreToolUse` events), `nudge.mjs` (`PreInvocation` playbook nudges), `stop-check.mjs` (opt-in `KOMPUTA_STOP_CHECK=1` stop check), `rules/AGENTS.md`, `antigravity.test.sh`, and `README.md`. |
| `adapters/pi/` | Pi extension in full parity: `index.ts`, `dispatch.ts` (runs `gates/` fail-closed), `imports.ts` (`@path` expansion), `background.ts` (`bash_background`), `budget.ts` (context cap notice), `nudge.ts` / `nudge-hook.ts` / `nudge-rules.json`, `reply.ts`, tests, and `README.md`. |
| `gates/CONTRACT.md` | Shared PreToolUse guard contract: stdin JSON payload, fail-closed exit codes (exit 2), and environment variables. |
| `gates/gates.json` | Canonical guard manifest read by Antigravity (`adapters/antigravity/dispatch.mjs`), Pi (`adapters/pi/dispatch.ts`), and Claude Code (`scripts/install.sh --agent claude`). |
| `gates/shell-parse.sh` | Shared shell-command parser sourced by Bash guards (`block-dangerous-git.sh`, `block-destructive-delete.sh`) to avoid fragile ad-hoc regexes. |
| `gates/block-secret-write.sh` | Guard for Write/Edit/`apply_patch`: refuses secret patterns (private keys, cloud/API tokens) and names `HOOK_SECRET_TOOL`. |
| `gates/block-credential-read.sh` | Guard for Read/Grep/Bash: refuses reading credential files (`.env`, SSH keys, `.netrc`, agent credentials) and OneDev `projects/<id>/setting` into model context. |
| `gates/block-dangerous-git.sh` | Guard for Bash: refuses unpinned force pushes, force pushes to default branches, `git reset --hard`, `git clean -f`, whole-tree discards, unmerged `git branch -D`, and branch switches in shared checkouts. Tested by `gates/block-dangerous-git.test.sh`. |
| `gates/block-destructive-delete.sh` | Guard for Bash: refuses irreversible deletes (forge repos/projects/orgs, wiki spaces, recursive `rm`/`find -delete`/`rsync --delete`/`mv /dev/null`/`rmtree` of `.git`, `/`, `~`, other checkouts, home top-level, unresolved substitutions, or outside-checkout globs). Tested by `gates/block-destructive-delete.test.sh`. |
| `gates/block-name-kill.sh` | Guard for Bash: refuses killing processes by name (`pkill` without `-P <pid>`, `killall`, `fuser -k`, `kill` from `pgrep`/`pidof`), and checks literal PID ownership in Pi sessions. Tested by `gates/block-name-kill.test.sh`. |
| `gates/block-foreground-wait.sh` | Guard for Bash: refuses unbounded `while`/`until` sleep loops without `timeout` in all sessions, and foreground waits or sleeps over 10 s inside Herdr workers. Tested by `gates/block-foreground-wait.test.sh`. |
| `gates/block-operator-screen.sh` | Guard for worker sessions: refuses opening browsers or calling desktop browser tools on the operator's screen. Tested by `gates/block-operator-screen.test.sh`. |
| `gates/nudge-prompt.sh` | Optional Claude Code `UserPromptSubmit` hook running the shared playbook nudge (`adapters/pi/nudge-rules.json`). Tested by `gates/nudge-prompt.test.sh`. |
| `gates/gates.test.sh` | Hostile-payload test suite for `block-secret-write.sh`, `block-credential-read.sh`, and fail-closed contract checks. |
| `gates/check-live.sh` | Verifies live installations across Antigravity, Pi, and Claude Code against this checkout. Tested by `gates/check-live.test.sh`. |
| `herdr/sitrep-live/` | Local-only Herdr Operator Inbox mod (`main.js`, `logic.js`, `logic.test.mjs`, `mod.json`): polls `hc ls --json` every 3 s and lists waiting/blocked panes oldest-first with 1-click **Go to pane**. |
| `process/playbooks.toml`, `process/skills.toml` | Single source of truth for process playbooks, prompt nudges, template project playbooks, and the [Skills by role](/reference/playbook-skills) page. |
| `watcher/practice-watch` | Unattended Herdr session watcher (`on`, `waits`, `off`, `status`, `handover`, `pass [--apply]`): nudges idle watched leads, manages clean context handovers (capped at `WATCH_MAX_HANDOVERS`, default `3`; `WATCH_AUTO_ADOPT` is opt-in, default `0`), and invokes `WATCH_ALERT_CMD`. See [Run a session overnight](/guides/overnight). |
| `watcher/watcherctl` | Manages the watcher's systemd user timer (`install`, `uninstall`, `enable`, `disable`, `status`) pinned to a release export (`runner/current`). Tested with `watcher/practice-watch.test.sh`. |
| `starter/practice-lite/` | Self-contained, Windows-safe starter kit (`AGENTS.md`, `CLAUDE.md`, zero-dependency `.claude/hooks/guard.sh`, portable `/grill-me`, `/goal`, `/verify`, `/learn` workflow commands, and `deploy-app` skill template). See [Practice Lite](/guides/practice-lite). |
| `scripts/install.sh` | Installs or uninstalls skills, portable workflow commands (for Pi and Claude Code without shadowing Antigravity's built-ins), working-rules import, and guards for `--agent antigravity|pi|claude|all` (dry run by default; `--apply` mutates). |
| `scripts/check.sh` | Master repository test and lint runner executed locally and by the `check` CI job. |
| `scripts/check-branch-name.sh` | Validates `<kind>/<name>` branch names (and issue numbers on `feat/` and `fix/`) in CI (`scripts/ci-pr-checks.sh`) and local git hooks. |
| `scripts/ci-pr-checks.sh` | Pull request CI checks: branch-name validation and scrub-check enforcement (fails if `SCRUB_DENYLIST` is empty). |
| `scripts/check-skill-refs.sh` | Verifies every skill cross-reference inside `skills/`. |
| `scripts/doc-claims-check.py` | Deterministic documentation claim audit run in `scripts/check.sh`: verifies enforcement-matrix paths, `gates.json` guard parity, and repo-layout script references. Tested by `scripts/tests/doc-claims-check.test.sh`. |
| `scripts/handoff-risk-scan.py` | Fail-closed static risk scanner (`--brief-file`, `--brief-stdin`, `--repo`, `--strict`, `--json`) for unattended worker briefs and external handoffs. Tested by `scripts/tests/handoff-risk-scan.test.sh`. |
| `scripts/playbooks.py` | Generates `adapters/pi/nudge-rules.json`, template project playbooks, and docs playbook pages, and checks parity via `playbooks.py check`. |
| `scripts/last-reply.mjs` | Reads and redacts the last assistant reply from Antigravity, Pi, or Claude Code transcripts for Operator Inbox alerts. |
| `scripts/alert-webhook.sh` | Pluggable webhook notifier (`WATCH_ALERT_CMD`) supporting Mattermost, Slack, ntfy, or generic JSON payloads. |
| `scripts/sitrep-brief.py` | Deterministic Markdown/JSON collector for the `briefing` skill and scheduled digests: waiting and live Herdr terminals, active Antigravity conversations, open PRs (GitHub or OneDev), and recent commits. |
| `scripts/scrub-check.sh` | Blocks private hostnames, personal domains, emails, home paths, and denylist items from commits and mirror snapshots. |
| `scripts/release.sh`, `scripts/canary.sh` | Canary verification and release tagging scripts. |
| `scripts/publish-mirror.sh` | Publishes clean tagged snapshots restricted to `.mirror-paths` and `.mirror-binaries`. |
| `scripts/audit-builds.py`, `scripts/set-deps-pr-token.sh` | Audits CI schedules/forge vocabulary across projects and sets `DEPS_PR_TOKEN` safely via stdin. |
| `scripts/docs-prepare.mjs`, `scripts/docs-reference.sh`, `scripts/docs-smoke.mjs`, `scripts/docs-figures.py` | Docs pipeline: assembles `.site/`, generates Guards/Skills/Template/Changes pages, runs link and smoke checks, and renders diagram PNGs. |
| `site/`, `blume.config.ts`, `theme.css`, `public/` | Documentation pages, Blume site config, Komputa brand theme, and static assets for `docs.komputa.io`. |
| `wrangler.jsonc`, `.github/workflows/docs-deploy.yml`, `.onedev-buildspec.yml` | Cloudflare Worker docs deployment and CI pipelines (`check`, `template`, `docs`, `Duplicate code`, `Docs sync`, `Publish mirror`). |
| `archive/` | Retired automation kept for historical reference only; not covered by live checks ([The archive](/reference/archive)). |

## Next steps

- [How it fits](/explanation/how-it-fits): ownership boundaries across the practice, a project, and your workstation.
- [Enforcement matrix](/reference/enforcement): every rule mapped to its automated check.
- [Contribute to the practice](/guides/contribute): how to edit and test each area.
