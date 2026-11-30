#!/usr/bin/env bash
# Tests for gates/block-operator-screen.sh (MCP browser guard in workers).
set -uo pipefail
DIR=$(cd "$(dirname "$0")" && pwd)
HOOK=${1:-$DIR/block-operator-screen.sh}
FAIL=0 RUN=0
T=$(mktemp -d)
trap 'rm -rf -- "$T"' EXIT
mkdir -p "$T/bin"
cat >"$T/bin/hc" <<'STUB'
#!/bin/sh
echo "$STUB_HC"
STUB
chmod +x "$T/bin/hc"

run() { # run <want> <name> <json> [HC_ID] [STUB_HC]
  local out got
  RUN=$((RUN + 1))
  out=$(PATH="$T/bin:$PATH" HC_TERMINAL_ID="${4-}" STUB_HC="${5-}" "$HOOK" <<<"$3" 2>&1)
  got=$?
  if [[ $got != "$1" ]]; then
    printf 'FAIL %s: want %s got %s (%s)\n' "$2" "$1" "$got" "$out"
    FAIL=$((FAIL + 1))
  fi
}

WORKER='{"template":"owner","parent":"t1"}'
LEAD='{"template":null,"parent":null}'

run 0 "non-hc session allows mcp browser tool" '{"tool_name":"mcp__claude-in-chrome__navigate","tool_input":{}}' "" ""
run 0 "lead session allows mcp browser tool" '{"tool_name":"mcp__claude-in-chrome__navigate","tool_input":{}}' "t1" "$LEAD"
run 2 "worker blocks mcp__claude-in-chrome__*" '{"tool_name":"mcp__claude-in-chrome__navigate","tool_input":{}}' "t2" "$WORKER"
run 0 "worker allows ordinary Bash (OS env handles GUI isolation)" '{"tool_name":"Bash","tool_input":{"command":"git commit -m \"avoid headless: false\""}}' "t2" "$WORKER"
run 2 "worker refuses malformed JSON" '{bad json' "t2" "$WORKER"

if ((FAIL == 0)); then
  echo "block-operator-screen: $RUN checks passed"
else
  echo "block-operator-screen: $FAIL of $RUN failed"
  exit 1
fi
