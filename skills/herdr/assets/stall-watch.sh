#!/usr/bin/env bash
# The lead runs this as one background command. It polls the lead's live children and exits with one line
# naming a stalled worker, when no live children remain, or when STALL_MAX elapses.
#   stall-watch.sh
# A child is stalled when it has shown the same status for more than STALL_AFTER seconds (default 300) and is either
# working on one tool call, or idle without having reported.
# STALL_POLL is the poll gap in seconds (default 60). STALL_MAX caps total runtime in seconds (default 14400 = 4h).
# Exit 0: a worker is stalled, or no live children remain. 1: STALL_MAX exceeded or hc ls failed repeatedly. 2: missing env/tools.
set -Eeuo pipefail
shopt -s inherit_errexit
trap 'printf "%s: line %d: %s exited %d\n" "${0##*/}" "$LINENO" "$BASH_COMMAND" "$?" >&2' ERR

if [[ -z ${HC_TERMINAL_ID-} ]] || ! command -v hc >/dev/null || ! command -v jq >/dev/null; then
  printf 'stall-watch: needs an hc terminal (HC_TERMINAL_ID), hc and jq\n' >&2
  exit 2
fi
me=$HC_TERMINAL_ID
after=${STALL_AFTER:-300}
poll=${STALL_POLL:-60}
max_secs=${STALL_MAX:-14400}
started=$(date +%s)
ls_failures=0

while :; do
  now=$(date +%s)
  if ((now - started > max_secs)); then
    printf 'stall-watch: reached STALL_MAX (%ss) with no stalled worker\n' "$max_secs" >&2
    exit 1
  fi
  if ! listing=$(hc ls --json 2>/dev/null); then
    ls_failures=$((ls_failures + 1))
    if ((ls_failures >= 3)); then
      printf 'stall-watch: hc ls failed %d times in a row\n' "$ls_failures" >&2
      exit 1
    fi
    sleep "$poll"
    continue
  fi
  ls_failures=0
  mapfile -t children < <(jq -r --arg me "$me" '.terminals[]? | select(.parent == $me and .state == "live") | .address' <<<"$listing")
  if ((${#children[@]} == 0)); then
    printf 'stall-watch: no live children remain\n'
    exit 0
  fi
  for child in "${children[@]}"; do
    [[ -n $child ]] || continue
    line=$(hc get "$child" --json 2>/dev/null | jq -r --argjson now "$now" --argjson after "$after" '
      ((.status_ms // empty) / 1000) as $since
      | select(($now - $since) > $after)
      | if .status.state == "working" then "has run one step for \(($now - $since) / 60 | floor) min: \(.status.msg)"
        elif (.status.state == "done" or .status.state == "idle") and (.reported | not) then "has been idle for \(($now - $since) / 60 | floor) min without a report"
        else empty end') || continue
    if [[ -n $line ]]; then
      printf 'stall-watch: %s %s\n' "$child" "$line"
      exit 0
    fi
  done
  sleep "$poll"
done
