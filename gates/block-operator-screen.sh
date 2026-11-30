#!/bin/bash
# PreToolUse guard for browser-driving MCP tools (mcp__claude-in-chrome__*, Antigravity browser_*).
# Keeps automated Herdr workers off the operator's real browser and sign-ins.
# Bash GUI isolation is enforced at the OS layer (unset DISPLAY/WAYLAND_DISPLAY + BROWSER=none in hc run),
# eliminating fragile Bash regex false positives on commit messages and config edits.
# Fail-closed per gates/CONTRACT.md.
set -uo pipefail
# shellcheck disable=SC2329 # run by the EXIT trap
on_exit() {
  local rc=$?
  if ((rc != 0 && rc != 2)); then
    echo "BLOCKED [screen guard: internal error]: the guard failed (exit $rc), so the call is refused." >&2
    exit 2
  fi
}
trap on_exit EXIT

[[ -n ${HC_TERMINAL_ID-} ]] || exit 0
command -v jq >/dev/null || exit 1
me=$(hc get "$HC_TERMINAL_ID" --json 2>/dev/null) || exit 1
jq -e '.template != null or .parent != null' <<<"$me" >/dev/null || exit 0

INPUT=$(cat)
tool=$(jq -er '.tool_name | if type == "string" then . else error("bad tool_name") end' <<<"$INPUT" 2>/dev/null) || {
  echo "BLOCKED [screen guard: malformed payload]: input is not a valid JSON object with tool_name." >&2
  exit 2
}

case $tool in
  mcp__claude-in-chrome__*)
    echo "BLOCKED [screen guard]: '$tool' drives the operator's real browser. Use headless agent-browser or a hidden Xvfb display instead." >&2
    exit 2
    ;;
esac
exit 0
