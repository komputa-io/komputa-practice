#!/bin/bash
# shellcheck disable=SC2016 # single-quoted payloads are literal commands to judge
# Acceptance for the Pi gate adapter: Pi tool payloads go in, the contract's
# verdicts come out. Drives cli.ts, which shares dispatch.ts with the
# extension (index.ts), so what passes here is what Pi blocks.
# Secret samples are built by concatenation so this file holds no secret.
DIR=$(cd "$(dirname "$0")" && pwd)
CLI=$DIR/cli.ts
FAIL=0 RUN=0
STUB=$(mktemp -d)
trap 'rm -rf -- "$STUB" "$ERRLOG"' EXIT
# A worker terminal, as block-foreground-wait.test.sh stubs one.
printf '#!/bin/bash\n[[ $1 == get && -n ${STUB_HC-} ]] || exit 1\nprintf "%%s" "$STUB_HC"\n' >"$STUB/hc"
chmod +x "$STUB/hc"
WORKER='{"parent":"t1","template":"owner"}'

# run <payload> [extra env...]: pipes one Pi tool payload through the dispatcher.
# The dispatcher's stderr goes to $ERRLOG, so a FAIL line can say what broke.
ERRLOG=$(mktemp)
run() {
  local payload=$1
  shift
  printf '%s' "$payload" | env "$@" node "$CLI" 2>"$ERRLOG"
}

check() { # check <want exit> <payload> [extra env...]
  local want=$1 payload=$2 out got
  shift 2
  RUN=$((RUN + 1))
  out=$(run "$payload" "$@")
  got=$?
  if [[ $got != "$want" ]]; then
    echo "FAIL want $want got $got: ${payload:0:160} ${out:0:120}"
    sed 's/^/  stderr: /' "$ERRLOG" | head -5
    FAIL=$((FAIL + 1))
  fi
}

bash_cmd() { jq -nc --arg c "$1" '{tool:"bash",input:{command:$c}}'; }

# Tool-name translation: the same command, refused as Claude's Bash is.
check 2 "$(bash_cmd 'git reset --hard HEAD~1')"
check 2 "$(bash_cmd 'pkill -f some-service')"
check 2 "$(bash_cmd 'rm -rf /')"
check 0 "$(bash_cmd 'git status')"
# grep: a credential path is refused, an ordinary pattern passes.
check 0 "$(jq -nc '{tool:"grep",input:{pattern:"x"}}')"
check 2 "$(jq -nc '{tool:"grep",input:{path:".env",pattern:"KEY"}}')"
# read: a credential file is refused, a source file passes.
check 2 "$(jq -nc --arg p "$HOME/.ssh/id_rsa" '{tool:"read",input:{path:$p}}')"
check 0 "$(jq -nc --arg p "$DIR/dispatch.ts" '{tool:"read",input:{path:$p}}')"
# write: a secret in content is refused, clean content passes.
key="gh""p_$(printf 'a%.0s' {1..36})"
check 2 "$(jq -nc --arg c "token=$key" '{tool:"write",input:{path:"x.txt",content:$c}}')"
check 0 "$(jq -nc '{tool:"write",input:{path:"x.txt",content:"hello"}}')"
# edit: Pi's edits[] maps to MultiEdit; a secret in newText is refused.
check 2 "$(jq -nc --arg c "x=$key" '{tool:"edit",input:{path:"x.txt",edits:[{oldText:"a",newText:$c}]}}')"
check 0 "$(jq -nc '{tool:"edit",input:{path:"x.txt",edits:[{oldText:"a",newText:"b"}]}}')"
# edit: a legacy single edit maps to Edit.
check 2 "$(jq -nc --arg c "x=$key" '{tool:"edit",input:{path:"x.txt",oldText:"a",newText:$c}}')"

# Background synthesis: a worker's foreground sleep is refused with the Pi
# fix; the same command detached with & passes.
check 2 "$(bash_cmd 'sleep 40')" HC_TERMINAL_ID=t9 STUB_HC="$WORKER" PATH="$STUB:$PATH"
check 0 "$(bash_cmd 'sleep 40 &')" HC_TERMINAL_ID=t9 STUB_HC="$WORKER" PATH="$STUB:$PATH"
check 0 "$(bash_cmd 'nohup sleep 40 >/dev/null 2>&1')" HC_TERMINAL_ID=t9 STUB_HC="$WORKER" PATH="$STUB:$PATH"
msg=$(run "$(bash_cmd 'sleep 40')" HC_TERMINAL_ID=t9 STUB_HC="$WORKER" PATH="$STUB:$PATH")
RUN=$((RUN + 1))
if [[ $msg != *bash_background* || $msg == *run_in_background* ]]; then
  echo "FAIL the refusal names the Pi background fix, got: $msg"
  FAIL=$((FAIL + 1))
fi
# An unbounded loop is refused in every session, background or not.
check 2 "$(bash_cmd 'while true; do curl -s localhost; sleep 5; done &')"

# bash_background is a background Bash call: a worker's wait passes, the other gates and the loop check still judge it.
bg_cmd() { jq -nc --arg c "$1" '{tool:"bash_background",input:{command:$c}}'; }
check 0 "$(bg_cmd 'sleep 40')" HC_TERMINAL_ID=t9 STUB_HC="$WORKER" PATH="$STUB:$PATH"
check 2 "$(bg_cmd 'git reset --hard HEAD~1')"
check 2 "$(bg_cmd 'while true; do sleep 5; done')"

# Fail closed: a gate that errors, a missing gates dir, and a payload that is
# not JSON all refuse.
BAD=$(mktemp -d)
cp "$DIR/../../gates/gates.json" "$BAD/gates.json"
printf '#!/bin/bash\nexit 1\n' >"$BAD/block-dangerous-git.sh"
check 2 "$(bash_cmd 'git status')" KOMPUTA_GATES_DIR="$BAD"
check 2 "$(bash_cmd 'git status')" KOMPUTA_GATES_DIR=/nonexistent
RUN=$((RUN + 1))
if printf 'not json' | node "$CLI" >/dev/null 2>&1; then
  echo "FAIL a non-JSON payload is refused"
  FAIL=$((FAIL + 1))
fi
rm -rf -- "$BAD"

if ((FAIL == 0)); then echo "komputa-gates: $RUN checks passed"; else
  echo "komputa-gates: $FAIL of $RUN failed"
  exit 1
fi
