# Enforcement matrix

Every rule in `rules/working-rules.md` and `rules/leadonly-rules.md` is prose unless a row below names the machine check that holds it. When you add a check, add its row here. When a mistake can no longer happen, drop the rule.

## PreToolUse guards (`gates/gates.json`)

All guards follow `gates/CONTRACT.md`: fail-closed on malformed payloads or internal errors (exit 2), loaded across Antigravity (`adapters/antigravity/`), Pi (`adapters/pi/`), and Claude Code (`~/.claude/hooks/`).

| Rule | What holds it |
|---|---|
| Forced pushes use a pinned lease on non-default branches; no `git reset --hard`, `git clean -f`, whole-tree discard, unmerged `git branch -D`, or shared-checkout branch switch | `gates/block-dangerous-git.sh` (using shared parser `gates/shell-parse.sh`), tested by `gates/block-dangerous-git.test.sh` |
| No destructive delete that cannot be undone (forge repo/project/org/space delete, recursive `rm`/`find -delete`/`rsync --delete`/`mv /dev/null`/`rmtree` of `.git`, `/`, `~`, whole checkouts, home top-level, other sessions' tmp, unresolved substitutions, or outside-checkout globs) | `gates/block-destructive-delete.sh` (using `gates/shell-parse.sh`), tested by `gates/block-destructive-delete.test.sh` |
| No secrets written to files | `gates/block-secret-write.sh` (private keys, AWS `AKIA`/`ASIA`, GitHub/GitLab/OpenAI/Anthropic/Stripe/GCP/npm/PyPI/age/Slack tokens; covers Write, Edit, MultiEdit, `apply_patch`), tested by `gates/gates.test.sh` |
| No credential files read into model context | `gates/block-credential-read.sh` (covers Read, Grep, Bash including `< .env`, `$(<.env)`, single-stage safe counts/key-name checks, and OneDev `projects/<id>/setting`), tested by `gates/gates.test.sh` |
| No killing processes by name | `gates/block-name-kill.sh` (refuses `pkill` without `-P <pid>`, `killall`, `fuser -k`, and `kill` fed by `pgrep`/`pidof`; checks literal PID ownership in Pi sessions), tested by `gates/block-name-kill.test.sh` |
| No unbounded sleep loops anywhere; no foreground waits in Herdr workers | `gates/block-foreground-wait.sh` (refuses `while`/`until` sleep loops without `timeout` in all sessions, and worker foreground waits/sleeps > 10 s), tested by `gates/block-foreground-wait.test.sh` |
| No browser window opened on the operator's screen by a worker | `gates/block-operator-screen.sh` refuses `mcp__claude-in-chrome__*` in worker sessions; `skills/herdr/assets/agent.sh` unsets `DISPLAY`/`WAYLAND_DISPLAY` and sets `BROWSER=none` |

## Prompt nudges & session budgets

| Rule | What holds it |
|---|---|
| Process playbooks suggest the matching tier and skills once per scenario | `adapters/antigravity/nudge.mjs` (`PreInvocation`), `adapters/pi/nudge.ts`, and `gates/nudge-prompt.sh` (`UserPromptSubmit`), all reading `adapters/pi/nudge-rules.json` generated from `process/playbooks.toml` |
| Context budget (300k for workers, 250k for Claude/Pi leads; checkpoint cap for Antigravity) | On Pi, `adapters/pi/budget.ts` posts one notice at cap (`adapters/pi/budget.test.sh`). On watched sessions, `watcher/practice-watch` requests handover past `WATCH_CTX_K` (Claude/Pi) or `WATCH_AGY_MAX_CHECKPOINTS` (Antigravity transcript checkpoints, default `3`), capped by `WATCH_MAX_HANDOVERS` |
| Handover leaves no stray background shells | `watcher/practice-watch handover` terminates leftover shells in the session's process group by PID (`--keep` to preserve one), tested by `watcher/practice-watch.test.sh` |

## Repository, Copier template & CI checks

| Rule | What holds it |
|---|---|
| Every branch is `<kind>/<name>` (`feat`, `fix`, `docs`, `refactor`, `chore`, `perf`, `test`, `ci`, `prune`; `feat`/`fix` start with an issue number) | `scripts/check-branch-name.sh`, run in `scripts/ci-pr-checks.sh` (CI) and local git hooks; template gate checks it before commit and PR |
| No private item or secret in this shareable repo | `scripts/scrub-check.sh` in `.githooks/pre-commit` and `scripts/ci-pr-checks.sh` (fails CI when `SCRUB_DENYLIST` is empty), tested by `scripts/tests/scrub-check.test.sh` and `scripts/tests/ci-pr-checks.test.sh` |
| Every repo check runs on every PR | `scripts/check.sh` (`check`, `template`, `docs`, `Duplicate code` jobs in `.onedev-buildspec.yml`, enforced by branch protection on `main`) |
| Herdr skill, worker templates, and `role-args` name no hardcoded model | `no_model_names` in `scripts/check.sh` (`docs/model-selection.md`) |
| Process playbooks, skill metadata, prompt-nudge rules, and template project playbooks stay in step | `scripts/playbooks.py check` in `scripts/check.sh`, tested by `scripts/tests/playbooks.test.sh` |
| Enforcement matrix paths, registered guards, and repo-layout script references match live files | `scripts/doc-claims-check.py` in `scripts/check.sh`, tested by `scripts/tests/doc-claims-check.test.sh` |
| Unattended worker briefs and external handoffs are scanned for destructive, credential, or prod-mutation directives | `scripts/handoff-risk-scan.py` (opt-in `--strict` pre-dispatch gate; fail-closed exit 2 on invalid input), tested by `scripts/tests/handoff-risk-scan.test.sh` |
| Live guard copies match the repo across Antigravity, Pi, and Claude Code | `gates/check-live.sh` and `scripts/install.sh`, tested by `gates/check-live.test.sh` and `scripts/tests/install.test.sh` |
| Workstation watcher runs a release export, never a mutable working checkout | `watcher/watcherctl` enforces `runner/current` (`watcher/practice-watch.test.sh`) |
| Template releases tag only after canary jobs pass | `scripts/release.sh` refuses without a canary pass record for that commit (`docs/release.md`) |
| Private files never reach the public mirror | `scripts/publish-mirror.sh` copies only `.mirror-paths`, runs `scrub-check.sh`, blocks gitlinks and unapproved binaries (`scripts/tests/publish-mirror.test.sh`) |
| Project has one semver version with one source, tagged on release | Template `scripts/version-check.sh` (run by `gate.sh`) and `scripts/tag-release.sh` |
| Source files over 5,000 tokens trigger a refactor issue prompt | Template `scripts/gate.sh --fast` warns when a staged source file exceeds the cap |
| Functions stay below complexity 15 / 50 statements | Template `ruff.toml` (`C901`, `PLR0915`) and ESLint rules in `scripts/gate.sh` |
| PR Deslop findings require a fix or recorded decision | Template `Duplicate code` CI job verifies `.deslop-decisions` and runs second-model review on keeps |
| Vulnerable dependencies do not merge | Template `scripts/gate.sh` runs Trivy lock-file scans (Python, TypeScript, .NET) and `cargo deny` (Rust) |
| Verified secrets in git history are caught | Template `Secret scan nightly` runs TruffleHog `--only-verified` and files high-priority issues |
| Services and apps get periodic agent security reviews | Template `Security review` job (`scripts/security-review.sh` + `scripts/security-issues.sh`) |
| Weekly dependency updates only auto-merge verified lock-file diffs | Template `scripts/update-deps.sh` allowlist (lock files + sigstore-verified `trivy.pin`) with isolated publish step |
