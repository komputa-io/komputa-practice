# Herdr operational notes

## Pane placement and layout

- Pass your own `herdr.space` and `herdr.tab` labels when spawning 1–2 workers.
- For 3+ workers, start the first of each group with only `herdr.space` so Herdr creates a new tab, read its tab id, and pass both labels to the next two:

```sh
herdr-app ls | jq -r --arg t <first-worker> '.spaces[].tabs[] | select(any(.terminals[]; .terminal == $t)) | .id'
```

- To move a misplaced worker without killing it: `herdr-app do terminal.park --terminal <t>`, then apply the target `herdr.space` / `herdr.tab` labels with `hc label`.
- If `hc get <t>` reports fewer than 12 rows on a stuck pane, move it to its own tab before sending keys so input is not clipped.

## Reading worker screens safely

- Text after `❯` in a Claude Code input box may be autocomplete ghost text, not an operator reply. Only treat delivered prompts as operator input.
- `hc send` returning `"status":"done"` on an idle target is normal; verify with `hc read <t>` if uncertain.

## Local-model workers

- A role line set to `local` (or `--label model=local`) uses `~/.config/herdr-core/local-model.json` when healthy and no other live terminal holds `backend=local` (`docs/model-selection.md`).
- Scope local-model briefs to small fixes (~40k context) and always verify their PRs (including Tier 1). Escalate after 1 failed fix round.

## Restarting `hc` core cleanly

Never run a bare `hc server restart` from inside an agent terminal: the restarted daemon inherits agent session environment variables (`CLAUDE_CODE_CHILD_SESSION`, `HC_TERMINAL_ID`, etc.) and leaks them into every new worker. Always restart through systemd user manager:

```sh
systemd-run --user --collect --wait --quiet "$(command -v hc)" server restart
```

To expose a new environment variable to workers, set it via `systemctl --user set-environment NAME=value` (or `~/.config/environment.d/*.conf`) before restarting.
