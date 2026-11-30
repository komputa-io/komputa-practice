#!/bin/bash
# PreToolUse guard for Bash. Prevents unbounded sleep loops in every session, and
# prevents foreground waits in automated Herdr workers.
# Fail-closed per gates/CONTRACT.md.
set -uo pipefail
# shellcheck disable=SC2329 # run by the EXIT trap
on_exit() {
  local rc=$?
  if ((rc != 0 && rc != 2)); then
    echo "BLOCKED [wait guard: internal error]: the guard failed (exit $rc), so the call is refused." >&2
    exit 2
  fi
}
trap on_exit EXIT

command -v jq >/dev/null || {
  echo "BLOCKED [wait guard]: jq is not installed, so the call is refused." >&2
  exit 2
}

case ${KOMPUTA_HARNESS:-antigravity} in
  pi) BG_HINT="Run it with the bash_background tool, which tells you when it ends" ;;
  antigravity) BG_HINT="Let run_command background it (WaitMsBeforeAsync / IsDaemon) or use schedule instead of polling" ;;
  *) BG_HINT="Run it as a background command (run_in_background)" ;;
esac

refuse() {
  local what=${1//[$'\n\r\t']/ }
  ((${#what} > 120)) && what="${what:0:120}..."
  echo "BLOCKED [wait guard]: $what blocks the worker in the foreground. $BG_HINT, and go on working." >&2
  exit 2
}

INPUT=$(cat)
jq -e -s 'length == 1 and (.[0] | type == "object")' >/dev/null 2>&1 <<<"$INPUT" || {
  echo "BLOCKED [wait guard: malformed payload]: input is not one JSON object." >&2
  exit 2
}
tool=$(jq -r '.tool_name // "" | if type == "string" then . else error("bad tool_name") end' <<<"$INPUT" 2>/dev/null) || {
  echo "BLOCKED [wait guard: malformed payload]: tool_name is not a string." >&2
  exit 2
}
[[ $tool == Bash ]] || exit 0
background=$(jq -r '.tool_input.run_in_background // false' <<<"$INPUT" 2>/dev/null)
cmd=$(jq -er '.tool_input.command | if type == "string" then . else error("bad command") end' <<<"$INPUT" 2>/dev/null) || refuse "a malformed call"

nl=$'\n'
kw="(do|then|else|elif|if|while|until|\{|!)[[:space:]]+"
start="(^|[;&|(\`$nl]|\\\$\\(|hc[[:space:]]+run[^;&|$nl]*--[[:space:]]|(ba|z|da)?sh[[:space:]]+-[a-z]*c[[:space:]]+['\"])[[:space:]]*(${kw}|[A-Za-z_]+=[^[:space:]]*[[:space:]]+|env[[:space:]]+|nohup[[:space:]]+|timeout[[:space:]]+(-[A-Za-z]+[[:space:]]+[^[:space:]]+[[:space:]]+|--[a-z-]+=[a-z0-9]+[[:space:]]+)*[0-9.]+[smhd]?[[:space:]]+)*"

# Unbounded sleep loop check: only when `sleep` is inside a `while|until ... do ... done` body
# and not wrapped in `timeout [flags] N`.
loop_sleep="(^|[;&|(\`$nl]|\\\$\\(|['\"])[[:space:]]*(until|while)[[:space:]][^$nl]*[[:space:];]do[[:space:]]+([^;]|;[^[:space:]]|;[[:space:]]+[^d]|;[[:space:]]+d[^o])*sleep[[:space:]]"
bound="${start}timeout[[:space:]]+(-[A-Za-z]+[[:space:]]+[^[:space:]]+[[:space:]]+|--[a-z-]+=[a-z0-9]+[[:space:]]+)*[0-9]"
loop_head="(^|[;&|(\`$nl])[[:space:]]*(until|while)[[:space:]]"
has_unbounded_loop=0
if ! [[ $cmd =~ $bound ]]; then
  if [[ $cmd =~ $loop_sleep ]]; then
    has_unbounded_loop=1
  elif [[ $cmd =~ $loop_head ]] \
    && awk '/(^|[;&|(])[[:space:]]*(until|while)[[:space:]]/ { in_loop=1 }
         in_loop && /(^|[;&|(]|do)[[:space:]]+sleep[[:space:]]/ { found=1 }
         /(^|[;&|])[[:space:]]*done([[:space:];&|]|$)/ { in_loop=0 }
         END { exit !found }' <<<"$cmd"; then
    has_unbounded_loop=1
  fi
fi
if ((has_unbounded_loop)); then
  echo "BLOCKED [wait guard]: an until or while loop that sleeps, with no timeout, can run for ever. Wrap it in 'timeout N bash -c ...'. $BG_HINT, and go on working." >&2
  exit 2
fi

# Worker-only foreground wait checks.
[[ -n ${HC_TERMINAL_ID-} ]] || exit 0
me=$(hc get "$HC_TERMINAL_ID" --json 2>/dev/null) || exit 1
jq -e '.template != null or .parent != null' <<<"$me" >/dev/null || exit 0
[[ $background == true ]] && exit 0

waiting="${start}(gh[[:space:]]+([^;&|$nl]*[[:space:]])?pr[[:space:]]+checks[^;&|$nl]*--watch|gh[[:space:]]+([^;&|$nl]*[[:space:]])?run[[:space:]]+watch|watch[[:space:]]|odev[^;&|$nl]*(pr[[:space:]]+checks|build[[:space:]]+(run|rerun))[^;&|$nl]*--wait([[:space:]]|\$)|([^[:space:];&|]*/)?merge-on-green(\.sh)?([[:space:]]|\$)|hc[[:space:]]+wait([[:space:]]|\$))"
if [[ $cmd =~ $waiting ]]; then
  refuse "${BASH_REMATCH[0]#[;&|(\`$nl ]}"
fi

# Refuse `sleep infinity` or `sleep <args>` whose sum exceeds 10 seconds.
sleep_inf="${start}sleep[[:space:]]+inf(inity)?"
if [[ $cmd =~ $sleep_inf ]]; then
  refuse "sleep infinity"
fi

rest=$cmd
sleepre="${start}sleep[[:space:]]+(([0-9]+(\.[0-9]+)?[smhd]?[[:space:]]*)+)"
while [[ $rest =~ $sleepre ]]; do
  arg_str=${BASH_REMATCH[$((${#BASH_REMATCH[@]} - 3))]}
  total=0
  for tok in $arg_str; do
    if [[ $tok =~ ^([0-9]+(\.[0-9]+)?)([smhd]?)$ ]]; then
      n=${BASH_REMATCH[1]} unit=${BASH_REMATCH[3]}
      case $unit in m) mult=60 ;; h) mult=3600 ;; d) mult=86400 ;; *) mult=1 ;; esac
      total=$(awk -v t="$total" -v n="$n" -v m="$mult" 'BEGIN { printf "%.6f", t + n * m }')
    fi
  done
  if awk -v t="$total" 'BEGIN { exit !(t > 10) }'; then
    refuse "sleep $arg_str"
  fi
  rest=${rest#*"${BASH_REMATCH[0]}"}
done
exit 0
