#!/bin/bash
# PreToolUse guard for Bash in every session. Refuses `pkill` (except `pkill -P <pid>` where pid > 1),
# `killall`, `fuser -k`, and `kill` fed by `pgrep` or `pidof`, because killing by name can take down
# the operator's live apps or other sessions.
# In a Pi session (PI_SESSION_ID set), a literal `kill <pid>` also refuses live processes whose
# environment does not belong to this session or its subagents (normal `pid=$!; kill $pid` stays allowed).
# Fail-closed per gates/CONTRACT.md.
set -uo pipefail
# shellcheck disable=SC2329 # run by the EXIT trap
on_exit() {
  local rc=$?
  if ((rc != 0 && rc != 2)); then
    echo "BLOCKED [name kill: internal error]: the guard failed (exit $rc), so the call is refused." >&2
    exit 2
  fi
}
trap on_exit EXIT

refuse() {
  local what=${1//[$'\n\r\t']/ }
  ((${#what} > 80)) && what="${what:0:80}..."
  echo "BLOCKED [name kill]: '$what' kills by name, so it can hit a process that you did not start. Kill the PID you started (kill \$(cat server.pid)), or run the repo's own down script." >&2
  exit 2
}

command -v jq >/dev/null || exit 1
INPUT=$(cat)
jq -e -s 'length == 1 and (.[0] | type == "object")' >/dev/null 2>&1 <<<"$INPUT" || {
  echo "BLOCKED [name kill: malformed payload]: the hook input is not one JSON object." >&2
  exit 2
}
TOOL=$(jq -j '.tool_name // "" | if type == "string" then . else "" end' <<<"$INPUT")
[[ -n $TOOL && $TOOL != Bash ]] && exit 0
jq -e '.tool_input.command | type == "string"' >/dev/null 2>&1 <<<"$INPUT" || {
  echo "BLOCKED [name kill: malformed payload]: a Bash call with no command string." >&2
  exit 2
}
cmd=$(jq -j '.tool_input.command' <<<"$INPUT")
[[ $cmd == *kill* || $cmd == *pgrep* || $cmd == *pidof* || $cmd == *fuser* ]] || exit 0

# Strip quoted data strings while preserving bodies of `sh/bash/zsh -*c '...'` and `eval '...'`
# and avoiding single-quote/apostrophe collisions inside double quotes.
text=$(perl -0pe '
  s{
    ((?:(?:ba|z|da)?sh\s+-[a-z]*c|eval)\s+)(?:\x27([^\x27]*)\x27|"([^"]*)")
    | "([^"\$`]*)"
    | \x27([^\x27]*)\x27
  }{
    defined($1) ? ($1 . (defined($2) ? $2 : $3)) : (defined($4) ? "\"\"" : "\x27\x27")
  }gex
' <<<"$cmd")

nl=$'\n'
start="(^|[;&|(\`$nl]|\\\$\\(|(ba|z|da)?sh[[:space:]]+-[a-z]*c[[:space:]]+|eval[[:space:]]+)[[:space:]]*((do|then|else|elif|if|while|until|\{|!|sudo|env|nohup|xargs|exec|command)[[:space:]]+|[A-Za-z_]+=[^[:space:]]*[[:space:]]+|timeout[[:space:]]+(-[^[:space:]]+[[:space:]]+)*[0-9.]+[smhd]?[[:space:]]+)*"
byname="${start}([^[:space:];&|]*/)?(pkill|killall)([[:space:]][^;&|$nl]*|\$)"
rest=$text
while [[ $rest =~ $byname ]]; do
  hit=${BASH_REMATCH[0]}
  # `pkill -P <pid>` (pid > 1, or a variable like "$SERVER_PID") reaches children of one PID, not a name.
  p_var='[[:space:]]-P[[:space:]]*("?\$\{?[A-Za-z_][A-Za-z0-9_]*\}?"?|\$\([^)]+\))'
  if [[ $hit == *pkill* && (($hit =~ [[:space:]]-P[[:space:]]*([0-9]+) && ${BASH_REMATCH[1]} -gt 1) || $hit =~ $p_var) ]]; then
    :
  else
    refuse "${hit#"${hit%%[![:space:];&|(\`]*}"}"
  fi
  rest=${rest#*"$hit"}
done

byfuser="${start}([^[:space:];&|]*/)?fuser[[:space:]][^;&|$nl]*-[A-Za-z]*k"
if [[ $text =~ $byfuser ]]; then
  refuse "${BASH_REMATCH[0]#"${BASH_REMATCH[0]%%[![:space:];&|(\`]*}"}"
fi

fed="([^[:space:];&|]*/)?(kill|killall)[^;&|$nl]*(\\\$\\(|\`)[[:space:]]*(pgrep|pidof)[[:space:]]|(pgrep|pidof)[[:space:]][^;&$nl]*\\|[[:space:]]*xargs[[:space:]]+(sudo[[:space:]]+)?([^[:space:];&|]*/)?kill"
if [[ $text =~ $fed ]]; then
  refuse "${BASH_REMATCH[0]}"
fi

# Literal PID ownership check in Pi sessions (when PI_SESSION_ID is set).
mine=${PI_SESSION_ID:-}
if [[ -n $mine ]]; then
  bypid_sig="${start}([^[:space:];&|]*/)?kill[[:space:]]+(-s[[:space:]]+[A-Za-z0-9]+|-[A-Za-z0-9]+|--)[[:space:]]+(--[[:space:]]+)?(-?[0-9][0-9[:space:]-]*)"
  bypid_bare="${start}([^[:space:];&|]*/)?kill[[:space:]]+([0-9][0-9[:space:]-]*)"
  for bypid in "$bypid_sig" "$bypid_bare"; do
    rest=$text
    while [[ $rest =~ $bypid ]]; do
      hit=${BASH_REMATCH[0]}
      pid_list=${BASH_REMATCH[$((${#BASH_REMATCH[@]} - 1))]}
      for raw_pid in $pid_list; do
        pid=${raw_pid#-}
        [[ $pid =~ ^[0-9]+$ && $pid -gt 1 ]] || continue
        env_of=$(tr '\0' '\n' <"/proc/$pid/environ" 2>/dev/null) || continue
        own=$(sed -n 's/^PI_SESSION_ID=//p' <<<"$env_of")
        parent=$(sed -n 's/^PI_SUBAGENT_PARENT_SESSION=//p' <<<"$env_of")
        [[ $own == "$mine" || $parent == "$mine" ]] && continue
        cmdline=$(tr '\0' ' ' <"/proc/$pid/cmdline" 2>/dev/null | cut -c1-60 || echo "exited")
        echo "BLOCKED [kill by PID]: PID $pid is a live process that this session did not start (its command: $cmdline). Kill only what you started." >&2
        exit 2
      done
      rest=${rest#*"$hit"}
    done
  done
fi
exit 0
