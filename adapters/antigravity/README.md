# Antigravity Plugin (`adapters/antigravity/`)

Native Antigravity plugin packaging Komputa Practice's **guards** (`PreToolUse`), **playbook nudges** (`PreInvocation`), opt-in **stop verification** (`Stop`), and **Antigravity-native companion rules** (`rules/AGENTS.md`) for Antigravity CLI (`agy`), Antigravity IDE, and Antigravity 2.0.

## Install

```sh
scripts/install.sh --agent antigravity --apply
```

This links `adapters/antigravity/` into `~/.gemini/config/plugins/komputa-practice`, links `skills/*` into `~/.gemini/config/skills/` (and `~/.agents/skills/`), and imports `rules/working-rules.md` into `~/.gemini/config/AGENTS.md`.

## How it works

- **`hooks.json`**: Placed directly at the plugin root as Antigravity requires for native plugins.
- **`dispatch.mjs`**: Translates Antigravity's camelCase `PreToolUse` tool calls (`run_command`, `read_file`/`view_file`, `write_file`/`write_to_file`, `edit_file`/`replace_file_content`, `multi_replace_file_content`, `grep_search`, `browser_*`) into the shared guard contract (`gates/CONTRACT.md`) and runs every matching script from `gates/gates.json` fail-closed.
- **`nudge.mjs`**: Runs on `PreInvocation`, matching `lastUserInput` against `adapters/pi/nudge-rules.json` (generated from `process/playbooks.toml`) once per scenario per conversation.
- **`stop-check.mjs`**: Opt-in (`KOMPUTA_STOP_CHECK=1`). On normal completion (`NO_TOOL_CALL`, `continuationActive: false`) with uncommitted edits in a repo carrying `scripts/gate.sh`, prompts once to verify before stopping.

## Test

```sh
./adapters/antigravity/antigravity.test.sh
```
