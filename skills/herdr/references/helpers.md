# Herdr helpers and templates

Install or update templates and helper scripts together:

```sh
mkdir -p ~/.config/herdr-core/templates && cp assets/templates/*.md ~/.config/herdr-core/templates/ \
  && install -m 755 assets/agent.sh ~/.config/herdr-core/agent \
  && install -m 755 assets/role-args.sh ~/.config/herdr-core/role-args \
  && install -m 755 assets/operator-run.sh ~/.config/herdr-core/operator-run \
  && install -m 755 assets/merge-on-green.sh ~/.config/herdr-core/merge-on-green \
  && install -m 755 assets/report-to.sh ~/.config/herdr-core/report-to \
  && install -m 755 assets/stall-watch.sh ~/.config/herdr-core/stall-watch \
  && install -m 755 assets/compare-screens.sh ~/.config/herdr-core/compare-screens
```

## Scripts

- **`agent` (`assets/agent.sh`)**: Launches `claude` or `pi` with model arguments from `role-args`, unsets `DISPLAY`/`WAYLAND_DISPLAY`, and sets `BROWSER=none` so workers cannot open GUI windows on the operator's screen.
- **`role-args` (`assets/role-args.sh`)**: Reads role lines from `.claude/models.md`, `~/.claude/pstack-models.md`, or `--label model=` / `--label role=`. Supports `local` fallback when the local server is down or another live terminal holds `backend=local`. Tested by `scripts/tests/role-args.test.sh`.
- **`merge-on-green` (`assets/merge-on-green.sh`)**: Works on GitHub (`gh`) and OneDev (`odev`). Verifies local `HEAD`, clean tree, and forge PR head SHA before waiting or merging (exit 6 on mismatch). Supports `--no-merge <pr> <sha> <msg file>` for `code-ready` notifications, detects GitHub billing refusals (exit 3), fails fast on `DIRTY`/`CONFLICTING` PRs (exit 5), and honours `MERGE_ON_GREEN_TIMEOUT` (default 1800 s). Tested by `scripts/tests/merge-on-green.test.sh`.
- **`report-to` (`assets/report-to.sh`)**: Resolves the live parent lead address (following `lead.to` / `lead.from` handover chains). Tested by `scripts/tests/report-to.test.sh`.
- **`stall-watch` (`assets/stall-watch.sh`)**: Background watcher for a lead's live children. Exits 0 with a one-line alert when a worker is stuck on one step or idle without reporting past `STALL_AFTER` (300 s) or when no live children remain; caps total runtime with `STALL_MAX` (14400 s). Tested by `scripts/tests/stall-watch.test.sh`.
- **`operator-run` (`assets/operator-run.sh`)**: Opens a pane under the caller showing `<command>`, waits for Enter (cancels cleanly on Ctrl+D/EOF), runs it, and leaves a shell. Never pass secrets. Tested by `scripts/tests/operator-run.test.sh`.
- **`compare-screens` (`assets/compare-screens.sh`)**: Renders two URLs, HTML files, or images side by side at `390,1440,2560` px headlessly using Playwright Firefox and ImageMagick (`magick`). Stages in a temp dir and writes to `<out dir>` only on success. Tested by `scripts/tests/compare-screens.test.sh`.

## Templates (`assets/templates/*.md`)

- `owner`: Full PR lifecycle from build to green CI; merges on green for Tier 1 only, stops at `code-ready` for Tier 2/3 verification.
- `implementer`: Scoped code change inside one worktree; does not push or merge.
- `fixer`: Reproduces, root-causes, and fixes one bug with a regression test.
- `reviewer`: Read-only adversarial review; pass `--label role=verifier` for Tier 2/3 PR verification (labels `pr=<n> verdict=PASS|FAIL head=<sha>`).
