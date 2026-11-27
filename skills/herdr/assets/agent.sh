#!/usr/bin/env bash
# Starts a template worker's agent on the model its role line names, in the harness the lead chose, so one template
# serves Claude Code and Pi: "$HOME/.config/herdr-core/agent" feature
#   agent.sh <role line name>...   passed to role-args as they are
# The harness: the label harness=<claude|pi> on this terminal (hc run <template> --label harness=pi), else the
# program of the parent terminal (pi gives pi, claude-code gives claude: a worker takes its lead's harness), else
# $KOMPUTA_HARNESS, else claude. A missing parent, another program or a failed lookup passes to the next step.
# claude runs as `claude $(role-args --harness claude <roles>)`, the command the templates ran before.
# pi runs as `pi $(role-args --harness pi <roles>)`, with KOMPUTA_HARNESS=pi exported, so a helper or gate the worker
# runs words its advice for Pi. Pi loads the gates and the rules through the adapter in its settings
# (adapters/pi/README.md).
# It replaces itself with the agent (exec), so hc sees the agent's own process.
# Exit 2: wrong arguments or an unknown harness, with one line on stderr. Else the agent's exit code.
set -Eeuo pipefail
shopt -s inherit_errexit

(($# >= 1)) || {
  printf 'usage: agent.sh <role line name>...\n' >&2
  exit 2
}
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
role_args=$here/role-args
[[ -x $role_args ]] || role_args=$here/role-args.sh

harness='' program=''
if [[ -n ${HC_TERMINAL_ID:-} ]] && command -v hc >/dev/null && command -v jq >/dev/null; then
  me=$(hc get "$HC_TERMINAL_ID" 2>/dev/null || true)
  harness=$(jq -r '.labels.harness // empty' <<<"$me" 2>/dev/null || true)
  parent=$(jq -r '.parent // empty' <<<"$me" 2>/dev/null || true)
  if [[ -z $harness && -n $parent ]]; then
    program=$(hc ls --json 2>/dev/null | jq -r --arg p "$parent" '.terminals[] | select(.address == $p) | .agent // empty' 2>/dev/null || true)
  fi
fi
case $program in pi) harness=pi ;; claude-code) harness=claude ;; esac
harness=${harness:-${KOMPUTA_HARNESS:-claude}}

case $harness in
  claude | pi) ;;
  *)
    printf 'agent: unknown harness "%s" (label harness= or KOMPUTA_HARNESS): use claude or pi\n' "$harness" >&2
    exit 2
    ;;
esac
export KOMPUTA_HARNESS=$harness
args=$("$role_args" --harness "$harness" "$@")
# shellcheck disable=SC2086 # role-args prints flags and values with no spaces, to be split into words
exec "$harness" $args
