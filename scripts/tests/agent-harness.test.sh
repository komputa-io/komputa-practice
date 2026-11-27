#!/usr/bin/env bash
# Tests the harness order of skills/herdr/assets/agent.sh with a stand-in hc: label, parent's program, env, claude.
set -Eeuo pipefail
unset HC_TERMINAL_ID KOMPUTA_HARNESS
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
root=$(mktemp -d "${TMPDIR:-/tmp}/agent-harness-test.XXXXXX")
trap 'rm -rf -- "$root"' EXIT
mkdir "$root/bin"
cp "$repo/skills/herdr/assets/agent.sh" "$root/agent"
printf '#!/bin/sh\necho --model x\n' >"$root/role-args"
for h in claude pi; do printf '#!/bin/sh\necho %s\n' "$h" >"$root/bin/$h"; done
# shellcheck disable=SC2016 # the stub expands it when it runs
printf '#!/bin/sh\n[ -z "$FAIL" ] || exit 1\nif [ "$1" = get ]; then echo "$GET"; else echo "{\\"terminals\\":[$LS]}"; fi\n' >"$root/bin/hc"
chmod +x "$root"/bin/* "$root/role-args"
fail=0
child='{"parent":"t1"}'
at() { printf '{"address":"t1","agent":"%s"}' "$1"; } # the parent terminal
# name | get | ls | env KOMPUTA_HARNESS | hc fails | want
while IFS='|' read -r name get ls env failing want; do
  got=$(HC_TERMINAL_ID=t2 PATH=$root/bin:$PATH GET=$get LS=$ls FAIL=$failing KOMPUTA_HARNESS=$env "$root/agent" feature 2>&1) || true
  if [[ $got == "$want" ]]; then echo "ok    $name"; else echo "FAIL  $name: want $want, got $got" && fail=1; fi
done <<EOT
label beats parent|{"labels":{"harness":"claude"},"parent":"t1"}|$(at pi)|||claude
Pi parent|$child|$(at pi)|||pi
Claude Code parent beats env|$child|$(at claude-code)|pi||claude
no parent: env|{}|$(at pi)|pi||pi
no parent, no env|{}|$(at pi)|||claude
other program: env|$child|$(at opencode)|pi||pi
parent gone|$child||||claude
hc fails|$child|$(at pi)||1|claude
EOT
exit $fail
