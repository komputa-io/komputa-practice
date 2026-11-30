#!/usr/bin/env bash
# Prints the address a worker sends its reports to: its parent, or the fresh lead after a handover.
#   report-to.sh            (in a worker: hc send "$(~/.config/herdr-core/report-to)" "<message>")
# Exit 0: address printed. 1: no target (no parent and no label). 2: missing HC_TERMINAL_ID, hc, or jq.
set -Eeuo pipefail
shopt -s inherit_errexit
trap 'printf "%s: line %d: %s exited %d\n" "${0##*/}" "$LINENO" "$BASH_COMMAND" "$?" >&2' ERR

if [[ -z ${HC_TERMINAL_ID-} ]] || ! command -v hc >/dev/null || ! command -v jq >/dev/null; then
  printf 'report-to: needs an hc terminal (HC_TERMINAL_ID), hc and jq\n' >&2
  exit 2
fi

# one_live <cwd-or-empty> [FILTER...]: the address of the single live terminal matching FILTER and cwd.
one_live() {
  local want_cwd=$1
  shift
  hc ls --json "$@" 2>/dev/null | jq -r --arg cwd "$want_cwd" '[.terminals[]? | select(.state == "live" and ($cwd == "" or .cwd == $cwd))
    | .address] | if length == 1 then .[0] else empty end' || true
}

to=$(hc get "$HC_TERMINAL_ID" --json | jq -r '.labels["lead.to"] // .parent // empty')
[[ -n $to ]] || exit 1
for _ in 1 2 3 4 5; do
  info=$(hc get "$to" --json 2>/dev/null) || info='{}'
  jq -e '.state == "live" and .labels["watch.old"] != "1"' <<<"$info" >/dev/null && break
  next=$(one_live "" --label "lead.from=$to")
  if [[ -z $next ]]; then
    target_cwd=$(jq -r '.foreground.cwd // .cwd // ""' <<<"$info")
    if [[ -n $target_cwd ]]; then
      next=$(one_live "$target_cwd" --label lead=1)
    fi
  fi
  [[ -n $next && $next != "$to" ]] || break
  to=$next
done
printf '%s\n' "$to"
