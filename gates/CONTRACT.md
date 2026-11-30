# Guard Contract (`gates/`)

Every guard script in `gates/` obeys this contract, regardless of which coding
agent drives it (**Antigravity** via `adapters/antigravity/dispatch.mjs`, **Pi**
via `adapters/pi/dispatch.ts`, or **Claude Code** via `~/.claude/settings.json`).

## Single Source of Truth

`gates/gates.json` is the single manifest of active PreToolUse guards and their
contract tool matchers (`Bash`, `Read`, `Grep`, `Write`, `Edit`, `MultiEdit`,
`mcp__claude-in-chrome__.*`). All three runtimes read or install from it.

## Input (stdin)

One JSON object on stdin:

```json
{
  "tool_name": "Bash",
  "tool_input": { "command": "git status", "run_in_background": false },
  "cwd": "/path/to/repo",
  "session_id": "optional",
  "transcript_path": "optional"
}
```

## Exit Codes & Fail-Closed Guarantee

- **Exit `0`**: The tool call is allowed.
- **Exit `2`**: The tool call is refused. Exactly one single-line reason starting
  with `BLOCKED` is written to stderr.
- **Any other exit code, crash, timeout, missing `jq`, malformed JSON, non-object
  payload, or wrong-typed required `tool_input` field**: Treated as a refusal
  (fail closed).

## Environment Variables

| Variable | Set by | Meaning |
|---|---|---|
| `KOMPUTA_HARNESS` | Adapter (`antigravity`, `pi`, `claude`) | Adjusts hint wording only (never weakens a security decision). |
| `KOMPUTA_GATES_DIR` | Optional override | Directory containing `gates.json` and guard scripts. |
| `HOOK_SECRET_TOOL` | Operator env | Name of the secret-retrieval command shown in secret-guard hints. |
| `HC_TERMINAL_ID` | Herdr | Worker detection for `block-foreground-wait.sh`, `block-operator-screen.sh`, and shared-checkout checks in `block-dangerous-git.sh`. |
| `PI_SESSION_ID` | Pi | Enables literal-PID ownership checks in `block-name-kill.sh`. |
