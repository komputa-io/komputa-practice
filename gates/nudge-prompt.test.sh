#!/bin/bash
# Tests for nudge-prompt.sh, the Claude Code prompt nudge: a bug report gets the playbook for the operator and the agent,
# the same scenario is silent the second time, `skip` turns it off, and a missing checkout or node means no output.
DIR=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$DIR/.." && pwd -P)
FAIL=0
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
run() { # run <prompt>: the hook's stdout, for a fixed session
  jq -n --arg p "$1" '{session_id: "s1", prompt: $p}' | XDG_RUNTIME_DIR=$root KOMPUTA_PRACTICE_DIR=${REPO_DIR:-$REPO} "$DIR/nudge-prompt.sh"
}
expect() { # expect <name> <got> <pattern, or EMPTY>
  if [[ $3 == EMPTY ]]; then
    [[ -z $2 ]] && return
  elif [[ $2 == *"$3"* ]]; then
    return
  fi
  printf 'FAIL %s: %s\n' "$1" "$2"
  FAIL=1
}
bug='the login is broken and users see a crash on click'
out=$(run "$bug")
expect 'a bug report is nudged for the agent' "$(jq -r .hookSpecificOutput.additionalContext <<<"$out")" 'Playbook: Fix a bug'
expect 'and for the operator' "$(jq -r .systemMessage <<<"$out")" 'Playbook: Fix a bug'
expect 'the same scenario is silent the second time' "$(run "$bug")" EMPTY
expect 'skip turns it off' "$(run skip | jq -r .decision)" block
expect 'and it stays off' "$(run 'we need a new app to track gym sessions, start from scratch')" EMPTY
expect 'no checkout means no output' "$(REPO_DIR=$root run "$bug")" EMPTY
exit "$FAIL"
