#!/usr/bin/env bash
# Checks live installations of Komputa Practice across Antigravity, Pi, and Claude Code
# against this checkout (gates/gates.json, adapters/antigravity, adapters/pi, rules/).
# Skips any agent whose config directory/settings file is not installed.
# Exit 0: every installed agent is in step. 1: drift or missing guard. 2: jq missing.
set -Eeuo pipefail
shopt -s inherit_errexit
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
rules=$(cd -- "$here/../rules" && pwd -P)/working-rules.md
command -v jq >/dev/null || {
  echo "check-live: jq is not installed" >&2
  exit 2
}

rc=0
checked=0

check_rules_import() { # check_rules_import <label> <dir> <ctx_file...>
  local label=$1 dir=$2 ctx ref imported=
  shift 2
  for ctx in "$@"; do
    [[ -f $ctx ]] || continue
    while IFS= read -r ref; do
      ref=${ref/#\~/$HOME}
      [[ $ref == /* ]] || ref=$(dirname "$(realpath "$ctx")")/$ref
      [[ -f $ref && $(realpath "$ref") == "$rules" ]] && imported=1
    done < <(sed -n 's/^@\([^[:space:]]*working-rules\.md\)[[:space:]]*$/\1/p' "$ctx")
  done
  if [[ -n $imported ]]; then
    echo "$label: in step: global context imports working-rules.md"
  else
    echo "$label: no global context file in $dir imports $rules" >&2
    rc=1
  fi
}

# 1. Antigravity (primary): plugin link + global rules import.
gemini_dir=${GEMINI_CONFIG_DIR:-$HOME/.gemini/config}
agy_plugin=$gemini_dir/plugins/komputa-practice
if [[ -e $agy_plugin || -L $agy_plugin ]]; then
  checked=$((checked + 1))
  want_agy=$(cd -- "$here/../adapters/antigravity" && pwd -P)
  if [[ -d $agy_plugin && $(cd -- "$agy_plugin" && pwd -P) == "$want_agy" ]]; then
    echo "antigravity: in step: plugin links to $want_agy"
  elif [[ -d $agy_plugin ]] && diff -rq --exclude='*.test.*' "$want_agy" "$agy_plugin" >/dev/null; then
    echo "antigravity: in step: plugin copy matches $want_agy"
  else
    echo "antigravity: differs: $agy_plugin (re-run scripts/install.sh --agent antigravity --apply)" >&2
    rc=1
  fi
  check_rules_import "antigravity" "$gemini_dir" "$gemini_dir/AGENTS.md" "$gemini_dir/GEMINI.md"
fi

# 2. Claude Code: compare every guard in gates/gates.json + helpers against live copies & settings.json.
claude_dir=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
settings=${CLAUDE_SETTINGS:-$claude_dir/settings.json}
if [[ -f $settings ]]; then
  checked=$((checked + 1))
  # Check every registered hook matches the repo copy
  while IFS= read -r cmd; do
    live=${cmd/#\~/$HOME}
    name=$(basename "$live")
    if [[ ! -f $here/$name ]]; then
      echo "no copy here: $name" >&2
      rc=1
    elif ! cmp -s "$live" "$here/$name"; then
      echo "differs: $name (cp $here/$name $live, after review)" >&2
      rc=1
    else
      echo "in step: $name"
    fi
  done < <(jq -r '.hooks[][]?.hooks[]?.command // empty' "$settings" | sort -u)

  # Check no PreToolUse guard from gates/gates.json is missing from settings.json
  while IFS= read -r want_cmd; do
    if ! jq -e --arg c "$want_cmd" '[.hooks.PreToolUse[]?.hooks[]?.command] | index($c)' "$settings" >/dev/null; then
      echo "missing from $settings: $(basename "$want_cmd")" >&2
      rc=1
    fi
  done < <(jq -r '.PreToolUse[].hooks[].command' "$here/gates.json")

  # Check every helper file listed in gates/gates.json exists and matches in live hooks dir
  while IFS= read -r helper; do
    live=$claude_dir/hooks/$helper
    if [[ ! -f $live ]] || ! cmp -s "$here/$helper" "$live"; then
      echo "helper differs or missing: $helper" >&2
      rc=1
    fi
  done < <(jq -r '.helpers[]? // empty' "$here/gates.json")

  # Check every PreToolUse hook blocks on failure
  while IFS= read -r cmd; do
    echo "not blocking on failure: $(basename "$cmd")" >&2
    rc=1
  done < <(jq -r '.hooks.PreToolUse[]?.hooks[]? | select(.onFailure != "block") | .command' "$settings")
fi

# 3. Pi: checks adapters/pi extension registration and working-rules.md import.
pi_dir=${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}
pi_settings=$pi_dir/settings.json
if [[ -f $pi_settings ]]; then
  checked=$((checked + 1))
  adapter=$(cd -- "$here/../adapters/pi" && pwd -P)
  loaded='' stale=''
  while IFS= read -r ext; do
    ext=${ext/#\~/$HOME}
    [[ $ext == /* ]] || ext=$pi_dir/$ext
    [[ -d $ext && -f $ext/index.ts ]] || continue
    if [[ $(cd -- "$ext" && pwd -P) == "$adapter" ]] || diff -rq --exclude='*.test.*' "$adapter" "$ext" >/dev/null; then
      loaded=1
    elif [[ $(basename "$ext") == komputa-adapter ]]; then
      stale=$ext
    fi
  done < <(jq -r '.extensions[]? // empty' "$pi_settings")
  if [[ -n $loaded ]]; then
    echo "pi: in step: $pi_settings loads the gate adapter"
  elif [[ -n $stale ]]; then
    echo "pi: differs: $stale (rm -r $stale && cp -r $adapter $stale, after review)" >&2
    rc=1
  else
    echo "pi: the gate adapter is not loaded: add \"$adapter\" to extensions in $pi_settings" >&2
    rc=1
  fi
  check_rules_import "pi" "$pi_dir" "$pi_dir/AGENTS.override.md" "$pi_dir/AGENTS.md" "$pi_dir/CLAUDE.md"
fi

if ((checked == 0)); then
  echo "check-live: no installed agent config found (checked Antigravity, Claude Code, Pi)"
fi
exit $rc
