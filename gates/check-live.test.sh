#!/usr/bin/env bash
# Tests for gates/check-live.sh across Antigravity, Pi, and Claude Code.
set -uo pipefail
DIR=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$DIR/.." && pwd -P)
FAIL=0 RUN=0
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
pi=$root/pi
gemini=$root/gemini
mkdir -p "$pi" "$gemini"

check() { # check <want exit> <name> [output must contain]
  local out got
  RUN=$((RUN + 1))
  out=$(HOME=$root GEMINI_CONFIG_DIR=$gemini CLAUDE_SETTINGS=${CLAUDE_S:-$root/no-claude.json} PI_CODING_AGENT_DIR=$pi "$DIR/check-live.sh" 2>&1)
  got=$?
  if [[ $got != "$1" || (-n ${3-} && $out != *"$3"*) ]]; then
    printf 'FAIL %s: want %s got %s\n%s\n' "$2" "$1" "$got" "$out"
    FAIL=$((FAIL + 1))
  fi
}

check 0 'no agent settings: clean no-op without jq error'
printf '{"extensions":[]}\n' >"$pi/settings.json"
check 1 'Pi without the adapter fails and names the fix' 'the gate adapter is not loaded'
jq -n --arg a "$REPO/adapters/pi" '{extensions:[$a]}' >"$pi/settings.json"
check 1 'the adapter loaded but no context file importing the rules fails' 'imports'
printf '# global\n\n@%s/rules/working-rules.md\n' "$REPO" >"$root/CLAUDE.md"
ln -s "$root/CLAUDE.md" "$pi/AGENTS.md"
check 0 'the adapter loaded and AGENTS.md linked to a file that imports the rules passes'
ln -s "$REPO" "$root/practice"
jq -n '{extensions:["~/practice/adapters/pi"]}' >"$pi/settings.json"
printf '@~/practice/rules/working-rules.md\n' >"$root/CLAUDE.md"
check 0 'a ~ path to the adapter and to the rules passes'
printf '@~/practice/rules/other.md\n' >"$root/CLAUDE.md"
check 1 'an import of another file fails'

# Reviewed Pi copy passes while identical, fails on drift
cp -r "$REPO/adapters/pi" "$pi/komputa-adapter"
jq -n --arg a "$pi/komputa-adapter" '{extensions:[$a]}' >"$pi/settings.json"
printf '@%s/rules/working-rules.md\n' "$REPO" >"$root/CLAUDE.md"
check 0 'an identical copy of the adapter passes'
echo '// drift' >>"$pi/komputa-adapter/index.ts"
check 1 'a copy that differs fails and names the fix' 'differs'
rm -rf "$pi/komputa-adapter" "$pi/settings.json"

# Claude Code: empty hooks object must FAIL because gates.json hooks are missing
printf '{"hooks":{}}\n' >"$root/empty-claude.json"
CLAUDE_S=$root/empty-claude.json check 1 'Claude settings missing gates.json hooks fails' 'missing from'

# Antigravity: plugin link + AGENTS.md rules import
mkdir -p "$gemini/plugins"
ln -s "$REPO/adapters/antigravity" "$gemini/plugins/komputa-practice"
check 1 'Antigravity plugin without rules import fails' 'imports'
printf '@%s/rules/working-rules.md\n' "$REPO" >"$gemini/AGENTS.md"
check 0 'Antigravity plugin + rules import passes'

if ((FAIL == 0)); then
  echo "check-live: $RUN checks passed"
else
  echo "check-live: $FAIL of $RUN failed"
  exit 1
fi
