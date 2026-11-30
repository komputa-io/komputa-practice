#!/bin/bash
# shellcheck disable=SC2016 # the $( ) and backticks in the samples are literal
# Feed block-name-kill.sh payloads and check its exit code: 2 blocks, 0 passes.
#   block-name-kill.test.sh [hook]   (default: the hook beside it)
DIR=$(cd "$(dirname "$0")" && pwd)
HOOK=${1:-$DIR/block-name-kill.sh}
FAIL=0 RUN=0
check() { # check <want> <command>
  RUN=$((RUN + 1))
  local got
  jq -nc --arg c "$2" '{tool_name:"Bash",tool_input:{command:$c}}' | "$HOOK" 2>/dev/null
  got=$?
  if [[ $got != "$1" ]]; then
    echo "FAIL want $1 got $got: $2"
    FAIL=$((FAIL + 1))
  fi
}

# The incident, and its other forms.
check 2 'pkill -f "calendar-forge"'
check 2 'pkill calendar-forge'
check 2 'pkill -9 -f node'
check 2 'killall node'
check 2 '/usr/bin/killall -9 node'
check 2 'sudo pkill -f x'
check 2 'cd /x && pkill -f x'
check 2 'true; pkill x'
check 2 'cmd || pkill x'
check 2 'if true; then pkill x; fi'
check 2 "bash -c 'pkill -f x'"
check 2 'timeout 5 pkill x'
check 2 'FOO=1 pkill x'
check 2 'echo $(pkill x)'
check 2 'kill $(pgrep -f calendar-forge)'
check 2 'kill -9 `pidof node`'
check 2 'pgrep -f calendar-forge | xargs kill'
check 2 'pkill -P 12 -f x; pkill y'
# Allowed: a PID, the children of one PID, text that only names the command.
check 0 'kill 1234'
check 0 'kill -9 1234'
check 0 'kill $(cat server.pid)'
check 0 'pkill -P 1234'
check 0 'pkill -TERM -P "$SERVER_PID"'
check 0 'pgrep -f calendar-forge'
check 0 'ps aux | grep node'
check 0 'echo "pkill -f x"'
check 0 "git commit -m 'gate: refuse pkill and killall'"
check 0 'grep -rn killall scripts/'
check 0 'cat gates/block-name-kill.sh'
check 0 'ls'
# A literal PID in a Pi session: a live process of another session is refused; one of this session or its subagent passes.
other=$(
  env PI_SESSION_ID=someone-else sleep 30 >/dev/null 2>&1 &
  echo $!
)
none=$(
  env -u PI_SESSION_ID -u PI_SUBAGENT_PARENT_SESSION sleep 30 >/dev/null 2>&1 &
  echo $!
)
mine=$(
  env PI_SESSION_ID=this-one sleep 30 >/dev/null 2>&1 &
  echo $!
)
child=$(
  env PI_SESSION_ID=a-subagent PI_SUBAGENT_PARENT_SESSION=this-one sleep 30 >/dev/null 2>&1 &
  echo $!
)
export PI_SESSION_ID=this-one
check 2 "kill $other"
check 2 "kill -9 $none"
check 2 "cd /x && kill -TERM $mine $other"
check 0 "kill $mine"
check 0 "kill -9 $child"
check 2 "bash -lc 'pkill -f x'"
check 2 'fuser -k 3000/tcp'
check 2 'pkill -P 1 -f x'
check 0 'kill -9 "$pid"'
check 0 "kill -$other \"\$pid\""
check 0 'kill ${XVFB_PID}'
check 0 'kill $(cat server.pid)'
check 0 'kill $!'
unset PI_SESSION_ID
check 0 "kill $other"
check 0 'kill $pid'
kill "$other" "$none" "$mine" "$child" 2>/dev/null
# A payload that is not a Bash call with a command.
RUN=$((RUN + 1))
echo '{"tool_name":"Read","tool_input":{"file_path":"pkill"}}' | "$HOOK" 2>/dev/null || {
  echo "FAIL Read passes"
  FAIL=$((FAIL + 1))
}
RUN=$((RUN + 1))
echo 'nonsense' | "$HOOK" 2>/dev/null
[[ $? == 2 ]] || {
  echo "FAIL malformed payload blocks"
  FAIL=$((FAIL + 1))
}

if ((FAIL == 0)); then echo "block-name-kill: $RUN checks passed"; else
  echo "block-name-kill: $FAIL of $RUN failed"
  exit 1
fi
