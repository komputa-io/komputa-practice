# The Pi adapter

Runs the komputa-practice gates (`gates/`) inside [Pi](https://pi.dev), and
expands Claude Code's `@path` imports in Pi's context files, so a Pi session
gets the working rules as a Claude Code session does. Every
Pi tool call the gates judge — `bash`, `read`, `write`, `edit` — is translated
into the gate contract payload (`gates/CONTRACT.md`) and piped through the
same gate scripts Claude Code runs, in the same order. A refusal blocks the
call with the gate's `BLOCKED:` line; a gate that fails or cannot start
blocks too.

- `index.ts` — the Pi extension (subscribes to `tool_call`).
- `dispatch.ts` — the translation and the gate runner. Imports nothing from
  Pi, so the extension and the test CLI share it.
- `cli.ts` — the test entry: one `{"tool": ..., "input": ...}` JSON object on
  stdin, the contract's exit code out. Not loaded by Pi.
- `komputa-gates.test.sh` — the acceptance suite: tool-name translation,
  background synthesis, the Pi refusal wording, fail-closed behaviour.
- `imports.ts` — finds the `@path` imports of the loaded context files with
  Claude Code's rules: a relative path resolves from the importing file, `~/`
  is home, an import in code is text, imports nest to a depth of 5, and only
  a token that names a file is an import. The extension adds the imported
  text as the `context_imports` system prompt section on each agent start.
  `imports.test.mjs` (run by `imports.test.sh`) tests it.
- `budget.ts` — the context budget of `rules/leadonly-rules.md`. After each
  turn the extension reads Pi's context size. When it first passes the cap,
  it posts one message into the session: a worker (an hc terminal with a
  template or a parent) finishes its current unit, reports PARTIAL and stops;
  any other session writes a handoff at the next quiet point. A fall below
  the cap (a compaction) re-arms it. The caps are 300k tokens for a worker
  and `WATCH_CTX_K` thousand (default 250) for any other session, the
  variable `watcher/practice-watch` reads. `WATCH_WORKER_CTX_K` sets the
  worker cap, for a test run. `budget.test.mjs` (run by `budget.test.sh`)
  tests it.
- `nudge.ts` — the prompt nudge. When a prompt (a typed one: not a `/command`,
  not a `[bracketed]` message, at least four words) holds a trigger phrase of
  a scenario in `process/playbooks.toml`, one message tells the operator and
  the agent the playbook, its tier, the question to settle before starting,
  the skills and the docs page. It speaks once for each scenario in a session.
  Typing `skip` after a nudge turns the rest off for that session. It is
  advice and never blocks a prompt. The rules are in `nudge-rules.json`, which
  `scripts/playbooks.py nudge adapters/pi/nudge-rules.json` writes; `check`
  fails when the file is out of date. With no rules file there is no nudge.
  `nudge.test.mjs` (run by `nudge.test.sh`) tests it against real prompts.
  Claude Code gets the same nudge from `gates/nudge-prompt.sh`, a
  `UserPromptSubmit` hook that runs `nudge-hook.ts` with the same code and rules.

## Install

Add this directory to `extensions` in `~/.pi/agent/settings.json`, so every
Pi session loads it, and link Pi's global context file to Claude Code's:

```bash
settings=~/.pi/agent/settings.json
jq --arg a ~/Code/komputa-practice/adapters/pi '.extensions = ((.extensions // []) + [$a] | unique)' \
  "$settings" > "$settings.new" && mv "$settings.new" "$settings"
ln -s ~/.claude/CLAUDE.md ~/.pi/agent/AGENTS.md
```

`gates/check-live.sh` checks both: it fails when Pi's settings do not load
this directory, or no global context file imports the working rules. To load a reviewed
copy instead, so that a feature-branch checkout never changes live gates,
copy the directory and name the copy in `extensions`:
`cp -r ~/Code/komputa-practice/adapters/pi ~/.pi/agent/komputa-adapter`.
The copy finds the gates in `~/.claude/hooks`, and `gates/check-live.sh`
fails when the copy differs from `adapters/pi`. For one
session only, `pi -e ~/Code/komputa-practice/adapters/pi` loads it too.

The adapter finds the gates on its own: `KOMPUTA_GATES_DIR` first, then the
`gates/` folder of the repo it ships in (resolved through a symlink), then
`~/.claude/hooks`. It exports `KOMPUTA_HARNESS=pi` so a refusal names the
Pi fix (for the wait gate: `bash_background`, since Pi's `bash` tool has no
background flag).

Worker rules that key on Herdr (`HC_TERMINAL_ID`) work unchanged: the gates
inherit the pane's environment.

## What differs from Claude Code

- Pi's bash tool has no `run_in_background` flag. The adapter adds the
  `bash_background` tool (`background.ts`, tested by `background.test.sh`):
  it starts the command detached, returns at once with a job id and a log
  path, and when the command ends posts its exit code and the last 40 lines
  of its output into the session, after the current tool calls or as a new
  turn when the agent is idle. The gates judge it as a background Bash call,
  and the wait gate's Pi refusal names it. A job outlives its Pi session, but
  its end is reported only while that session runs.
- A plain `bash` command that ends in `&` or starts with `nohup` or `setsid`
  also counts as background for the gates, but Pi reports nothing when it
  ends. The unbounded-loop check runs either way.
- Pi's `edit` carries `edits: [{oldText, newText}]`; the adapter maps it to
  the contract's `MultiEdit`, and a legacy single edit to `Edit`.
- Tools the gates do not judge (`grep`, `find`, `ls`, MCP tools) pass through
  ungated, as they do in Claude Code.
