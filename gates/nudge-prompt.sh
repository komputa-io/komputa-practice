#!/usr/bin/env bash
# The prompt nudge for Claude Code (UserPromptSubmit): when a prompt looks like a process scenario of
# process/playbooks.toml, tell the operator and the agent which playbook fits. Advice only: it never blocks a
# prompt, and it exits 0 when node, the repo or the rules are missing. `skip` after a nudge turns it off for the session.
# Resolves the checkout from KOMPUTA_PRACTICE_DIR, then relative to this script, then ~/Code/komputa-practice.
set -Eeuo pipefail
self_dir=$(cd -- "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}" 2>/dev/null || printf '%s' "${BASH_SOURCE[0]}")")" && pwd)
if [[ -n ${KOMPUTA_PRACTICE_DIR:-} && -f $KOMPUTA_PRACTICE_DIR/adapters/pi/nudge-hook.ts ]]; then
  hook=$KOMPUTA_PRACTICE_DIR/adapters/pi/nudge-hook.ts
elif [[ -f $self_dir/../adapters/pi/nudge-hook.ts ]]; then
  hook=$self_dir/../adapters/pi/nudge-hook.ts
else
  hook=$HOME/Code/komputa-practice/adapters/pi/nudge-hook.ts
fi
command -v node >/dev/null && [[ -f $hook ]] || exit 0
node "$hook" || exit 0
