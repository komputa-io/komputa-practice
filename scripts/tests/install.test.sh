#!/usr/bin/env bash
# Tests for scripts/install.sh in a throwaway HOME: a dry run changes nothing, --apply installs, a second run does nothing.
#   scripts/tests/install.test.sh
# shellcheck disable=SC2310 # the helpers run inside $( ) on purpose
set -Eeuo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../.." && pwd)
script=$repo/scripts/install.sh
root=$(mktemp -d "${TMPDIR:-/tmp}/install-test.XXXXXX")
trap 'rm -rf -- "$root"' EXIT

fail=0
expect() { # expect <name> <condition exit code>
  if [[ $2 == 0 ]]; then echo "ok    $1"; else
    echo "FAIL  $1"
    fail=1
  fi
}

run() { HOME=$1 "$script" "${@:2}"; }
snapshot() { (cd "$1" && find . -mindepth 1 | LC_ALL=C sort); }

for agent in claude pi; do
  h=$root/$agent
  mkdir -p "$h"
  out=$(run "$h" --agent "$agent")
  expect "$agent: a dry run says what it would do" "$([[ $out == *"would: link skill house-python"* && $out == *"Nothing was changed"* ]] && echo 0 || echo 1)"
  expect "$agent: a dry run changes nothing" "$([[ -z $(snapshot "$h") ]] && echo 0 || echo 1)"
  run "$h" --agent "$agent" --apply >/dev/null
  case $agent in
    claude) skills=$h/.claude/skills cmds=$h/.claude/commands ctx=$h/.claude/CLAUDE.md ;;
    pi) skills=$h/.agents/skills cmds=$h/.pi/agent/prompts ctx=$h/.pi/agent/AGENTS.md ;;
  esac
  expect "$agent: skills link back to the checkout" "$([[ $(readlink -f "$skills/house-python") == "$repo/skills/house-python" ]] && echo 0 || echo 1)"
  expect "$agent: workflow commands (grill-me, goal, verify, learn) link back to the checkout" "$(
    ok=0
    for c in grill-me goal verify learn; do
      [[ $(readlink -f "$cmds/$c.md") == "$repo/starter/practice-lite/.claude/commands/$c.md" ]] || ok=1
    done
    echo "$ok"
  )"
  expect "$agent: the rules import is in the instructions file" "$(grep -q "@.*working-rules.md" "$ctx" && echo 0 || echo 1)"
  before=$(snapshot "$h")
  ctx_before=$(cat "$ctx")
  out=$(run "$h" --agent "$agent" --apply)
  expect "$agent: a second run does nothing" "$([[ $out == *"nothing to do"* && $(snapshot "$h") == "$before" && $(cat "$ctx") == "$ctx_before" ]] && echo 0 || echo 1)"
done

h=$root/claude
n=$(jq '[.hooks.PreToolUse[].hooks[]] | length' "$h/.claude/settings.json")
want=$(jq '[.PreToolUse[].hooks[]] | length' "$repo/gates/gates.json")
expect "claude: each guard is registered once" "$([[ $n == "$want" ]] && echo 0 || echo 1)"
expect "claude: every registered hook is copied and in step" "$(HOME=$h "$repo/gates/check-live.sh" >/dev/null 2>&1 && echo 0 || echo 1)"
expect "pi: the adapter is loaded once" "$([[ $(jq '.extensions | length' "$root/pi/.pi/agent/settings.json") == 1 ]] && echo 0 || echo 1)"

# A settings file with the user's own keys keeps them.
h=$root/keep
mkdir -p "$h/.claude"
echo '{"model":"x","hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"mine.sh"}]}]}}' >"$h/.claude/settings.json"
run "$h" --agent claude --apply >/dev/null
expect "claude: the user's own settings and hooks are kept" "$(jq -e '.model == "x" and ([.hooks.PreToolUse[].hooks[].command] | index("mine.sh"))' "$h/.claude/settings.json" >/dev/null && echo 0 || echo 1)"

# Antigravity does not install command symlinks that would shadow its built-in slash commands.
h=$root/antigravity
mkdir -p "$h"
run "$h" --agent antigravity --apply >/dev/null
expect "antigravity: plugin links without shadowing native /grill-me or /goal commands" "$([[ $(readlink -f "$h/.gemini/config/plugins/komputa-practice") == "$repo/adapters/antigravity" && ! -e $h/.gemini/config/commands ]] && echo 0 || echo 1)"

# A skill or workflow command name taken by something else is left alone.
h=$root/taken
mkdir -p "$h/.claude/skills/house-python" "$h/.claude/commands"
echo "custom" >"$h/.claude/commands/grill-me.md"
out=$(run "$h" --agent claude --apply)
expect "a taken skill name is skipped, not replaced" "$([[ $out == *"skip:"* && -d $h/.claude/skills/house-python && ! -L $h/.claude/skills/house-python ]] && echo 0 || echo 1)"
expect "a taken workflow command is skipped, not replaced" "$([[ ! -L $h/.claude/commands/grill-me.md && $(cat "$h/.claude/commands/grill-me.md") == "custom" ]] && echo 0 || echo 1)"
run "$h" --agent claude --uninstall --apply >/dev/null
expect "uninstall: a user-owned workflow command file is preserved" "$([[ -f $h/.claude/commands/grill-me.md && ! -L $h/.claude/commands/grill-me.md && $(cat "$h/.claude/commands/grill-me.md") == "custom" ]] && echo 0 || echo 1)"

# Uninstall: a dry run changes nothing, --apply removes what was added and keeps the user's own settings.
h=$root/keep
before=$(snapshot "$h")
out=$(run "$h" --agent claude --uninstall)
expect "uninstall: a dry run says what it would do and changes nothing" "$([[ $out == *"would: remove skill link"* && $(snapshot "$h") == "$before" ]] && echo 0 || echo 1)"
run "$h" --agent claude --uninstall --apply >/dev/null
expect "uninstall: skills, workflow commands, hook copies and the rules import are gone" "$([[ -z $(find "$h/.claude/skills" -type l) && -z $(find "$h/.claude/commands" -type l) && ! -e $h/.claude/hooks/block-dangerous-git.sh ]] && ! grep -q working-rules "$h/.claude/CLAUDE.md" && echo 0 || echo 1)"
expect "uninstall: only the user's own hook and setting stay" "$(jq -e '.model == "x" and ([.hooks.PreToolUse[].hooks[].command] == ["mine.sh"])' "$h/.claude/settings.json" >/dev/null && echo 0 || echo 1)"
run "$root/pi" --agent pi --uninstall --apply >/dev/null
expect "uninstall: the Pi adapter is unloaded and no skill or prompt link stays" "$([[ $(jq '.extensions | length' "$root/pi/.pi/agent/settings.json") == 0 && -z $(find "$root/pi/.agents/skills" -type l) && -z $(find "$root/pi/.pi/agent/prompts" -type l) ]] && echo 0 || echo 1)"
out=$(run "$root/pi" --agent pi --uninstall --apply)
expect "uninstall: a second run does nothing" "$([[ $out == *"nothing to remove"* ]] && echo 0 || echo 1)"

# Misuse refuses.
expect "no --agent refuses" "$(run "$root" 2>/dev/null && echo 1 || echo 0)"

exit "$fail"
