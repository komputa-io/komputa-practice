#!/bin/bash
# shellcheck disable=SC2016 # single-quoted patterns are literal text to find
# Tests for practice-watch and watcherctl, against stub hc and systemctl commands on PATH.
#   watcher/practice-watch.test.sh
DIR=$(cd "$(dirname "$0")" && pwd)
T=$(mktemp -d)
trap 'rm -rf -- "$T"' EXIT
FAIL=0 RUN=0
mkdir "$T/bin"
cat >"$T/bin/hc" <<'EOF'
#!/bin/bash
printf '%s\n' "$*" >>"$STUB_LOG"
case $1 in
  ls)
    [[ -n ${STUB_LS-} ]] || exit 1
    case $* in
      *lead.to=*) printf '%s' "${STUB_LS_LEADTO:-{\"terminals\":[]\}}" ;;
      *watch.old=1*) printf '%s' "${STUB_LS_OLD:-{\"terminals\":[]\}}" ;;
      *watch=waits*) printf '%s' "${STUB_LS_WAITS:-{\"terminals\":[]\}}" ;;
      *watch=on*) printf '%s' "$STUB_LS" ;;
      *) printf '%s' "${STUB_LS_LIVE:-$STUB_LS}" ;;
    esac
    ;;
  get) v="STUB_GET_$2" && printf '%s' "${!v:-$STUB_GET}" ;;
  kill | rm) exit 0 ;;
  read) if [[ $* == *--json* ]]; then jq -nc --arg t "${STUB_READ-}" '{text:$t,complete:true}'; else printf '%s' "${STUB_READ-}"; fi ;;
  send)
    [[ -z ${HC_TERMINAL_ID-} ]] || printf 'LEAKED_HC_TERMINAL_ID=%s\n' "$HC_TERMINAL_ID" >>"$STUB_LOG"
    exit "${STUB_SEND_RC:-0}"
    ;;
  label) exit 0 ;;
  run)
    [[ -z ${STUB_RUN_FAIL-} ]] || exit 1
    [[ -z ${STUB_RUN_FAIL_RE-} || ! $* =~ $STUB_RUN_FAIL_RE ]] || exit 1
    printf '{"address":"t8"}'
    ;;
esac
EOF
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >>"$STUB_LOG"\n' >"$T/bin/systemctl"
cat >"$T/bin/loginctl" <<'EOF'
#!/bin/bash
printf '%s\n' "$*" >>"$STUB_LOG"
[[ $1 == show-user ]] && printf '%s' "${STUB_LINGER-}"
exit 0
EOF
printf '#!/bin/bash\nprintf "%%s\\n" "$1" >>"$STUB_ALERTS"\n' >"$T/alert"
chmod +x "$T/bin/hc" "$T/bin/systemctl" "$T/bin/loginctl" "$T/alert"

ok() { # ok WHAT CONDITION...: count a case; report it when the condition fails
  local what=$1
  shift
  RUN=$((RUN + 1))
  if ! "$@"; then
    echo "FAIL $what"
    FAIL=$((FAIL + 1))
  fi
}
logged() { grep -q -- "$1" "$T/log" 2>/dev/null; }
not_logged() { ! logged "$1"; }
lacks() { ! grep -q -- "$1" "$2"; }
alerts() { [[ $([[ -f $T/alerts ]] && wc -l <"$T/alerts" || echo 0) == "$1" ]]; }

LS='{"terminals":[{"address":"t7"}]}'
# What hc read shows: Claude Code's input box with a mode footer. A send needs the empty line (T3).
rule=$(printf '─%.0s' {1..40})
box() { printf '%s\n❯\u00a0%s\n%s\n  repo main  ctx %sk\n  ⏵⏵ bypass permissions on (shift+tab to cycle)\n' "$rule" "${1-}" "$rule" "${2-1}"; }
export STUB_READ
STUB_READ=$(box)
now=$(date +%s%3N)
# get STATE STATUS MINUTES_AGO [LABELS_JSON]: what hc get says about t7.
get() { jq -nc --arg st "$1" --arg s "$2" --argjson ms "$((now - $3 * 60000))" --argjson l "${4:-{\}}" \
  '{address:"t7", state:$st, status:{state:$s}, status_ms:$ms, cwd:"/repo", labels:({watch:"on"} + $l)}'; }
watch() { # watch ARGS...: run practice-watch with the stubs; output in $T/out
  rm -f "$T/log"
  env PATH="$T/bin:$PATH" STUB_LOG="$T/log" STUB_ALERTS="$T/alerts" STUB_LS="$LS" WATCH_ALERT_CMD="$T/alert" \
    XDG_RUNTIME_DIR="$T" WATCH_NOW_MS="$now" WATCH_START_WAIT=0 "$DIR/practice-watch" "$@" >"$T/out" 2>&1
}

# An idle session past the quiet time gets one nudge, and its count goes up.
HC_TERMINAL_ID=t99 STUB_GET=$(get live "done" 40) watch pass --apply
ok "an idle session is nudged" logged '^send t7 \[practice-watch\] This session has been idle for 40 minutes'
ok "hc send strips HC_TERMINAL_ID" not_logged 'LEAKED_HC_TERMINAL_ID'
ok "the nudge names the labels that stop it" logged 'hc label t7 watch=waits'
ok "the nudge count goes up" logged '^label t7 watch.nudges=1$'
# A dry run says so and sends nothing.
STUB_GET=$(get live idle 40) watch pass
ok "a dry run sends nothing" not_logged '^send'
ok "a dry run says what it would do" grep -q 'would nudge' "$T/out"
# Working, or idle for less than the quiet time: nothing.
STUB_GET=$(get live working 90) watch pass --apply
ok "a working session is left alone" not_logged '^send'
STUB_GET=$(get live idle 10) watch pass --apply
ok "a session idle for 10 minutes is left alone" not_logged '^send'
# Blocked on a prompt: an alert, never a send; once, not on every pass.
rm -f "$T/alerts"
STUB_GET=$(get live blocked 40) watch pass --apply
ok "a blocked session gets no send" not_logged '^send'
ok "a blocked session is an alert" alerts 1
key=$(grep -o 'watch.alerted=[^ ]*' "$T/log" | head -1 | cut -d= -f2)
STUB_GET=$(get live blocked 40 "{\"watch.alerted\":\"$key\"}") watch pass --apply
ok "the same blocked state is told once" alerts 1
# Out of nudges: an alert, no more nudges.
rm -f "$T/alerts"
STUB_GET=$(get live "done" 40 '{"watch.nudges":"12"}') watch pass --apply
ok "a session out of nudges gets no send" not_logged '^send'
ok "a session out of nudges is an alert" alerts 1
# An ended session is an alert.
rm -f "$T/alerts"
STUB_GET=$(get exited "done" 40) watch pass --apply
ok "an ended session is an alert" alerts 1
# A send that does not go through is not counted.
STUB_SEND_RC=1 STUB_GET=$(get live "done" 40) watch pass --apply
ok "a failed send is not counted" not_logged '^label t7 watch.nudges'
# A draft, a `!` line, a menu or an unreadable screen gets no send (T3): typed text would join the draft or run in a shell.
for shown in "$(box 'hello')" "$(box '! touch pw')" "$(printf '  Select model\n  ❯ 3.  Fable 5.2\n  Enter to save · Esc to cancel\n')" ''; do
  STUB_READ=$shown STUB_GET=$(get live "done" 40) watch pass --apply
  ok "no nudge into a pane that shows: ${shown:0:30}" not_logged '^send'
  ok "that nudge is not counted" not_logged '^label t7 watch.nudges'
  STUB_READ=$(box '' 260) STUB_GET=$(get live "done" 40) watch pass --apply
  ok "an empty box takes the handoff request again" logged '^send t7'
done
STUB_READ=$(box '! touch pw' 260) STUB_GET=$(get live working 5) watch pass --apply
ok "no handoff request into a draft" not_logged '^send'
ok "the refusal is one line on stderr" grep -q 'nothing typed' "$T/out"
# A Pi pane never gets `hc send`: the text goes to its reporter as a reply file, or nowhere.
mkdir -p "$T/home/.sitrep-live/pi-sessions"
pi_get() { jq -nc --arg ms "$((now - 2400000))" '{address:"t7", state:"live", status:{state:"done"}, status_ms:($ms|tonumber), foreground:{argv:["pi"], pid:4242}, labels:{watch:"on"}}'; }
STUB_GET=$(pi_get) HOME=$T/home watch pass --apply
ok "a Pi pane with no reporter gets no hc send" not_logged '^send'
ok "a Pi pane with no reporter is not nudged" not_logged '^label t7 watch.nudges'
echo '{"sessionId":"s-9"}' >"$T/home/.sitrep-live/pi-sessions/4242.json"
(timeout 20 bash -c 'until [[ -f "$1" ]]; do sleep 0.1; done; id=$(jq -r .id "$1"); printf "{\"id\":\"%s\",\"ok\":true}" "$id" >"$2"' _ "$T/home/.sitrep-live/pi-sessions/4242.reply.json" "$T/home/.sitrep-live/pi-sessions/4242.reply.done.json") &
STUB_GET=$(pi_get) HOME=$T/home watch pass --apply
wait
ok "a Pi reporter that takes it counts the nudge" logged '^label t7 watch.nudges=1$'
ok "a Pi nudge is a reply file, not hc send" not_logged '^send'
# A request already in the slot (an operator's answer pi-reporter has not taken) and its outcome stay as they are: the nudge yields.
pis="$T/home/.sitrep-live/pi-sessions"
echo '{"id":"answer-1","sessionId":"s-9","text":"yes"}' >"$pis/4242.reply.json"
echo '{"id":"answer-0","ok":true}' >"$pis/4242.reply.done.json"
STUB_GET=$(pi_get) HOME=$T/home watch pass --apply
ok "a nudge does not replace a waiting answer" grep -q '"id":"answer-1"' "$pis/4242.reply.json"
ok "a nudge leaves the outcome file" grep -q '"id":"answer-0"' "$pis/4242.reply.done.json"
ok "a nudge that yields is not counted" not_logged '^label t7 watch.nudges'
ok "it says a reply waits" grep -q 'a reply waits for this Pi' "$T/out"
# When hc does not answer, nothing is decided and the pass still exits 0.
LS='' STUB_GET=$(get live "done" 40) watch pass --apply
ok "a pass with hc down exits 0" test $? = 0
ok "a pass with hc down sends nothing" not_logged '^send'
# A context past the cap: one request for a handoff, in place of the idle nudge; once, not on every pass.
screen() { box '' "$1"; }
STUB_READ=$(screen 260) STUB_GET=$(get live working 5) watch pass --apply
ok "a big context is asked for a handoff" logged "^send t7 \[practice-watch\] This session's context is 260k tokens"
ok "the handoff request is recorded" logged '^label t7 watch.handoff=260k$'
ok "the handoff request names the handover command" logged 'practice-watch handover <the handoff file> t7 --apply'
STUB_READ=$(screen 260) STUB_GET=$(get live "done" 40) watch pass --apply
ok "the handoff request replaces the idle nudge" not_logged 'has been idle'
STUB_READ=$(screen 300) STUB_GET=$(get live working 5 '{"watch.handoff":"260k"}') watch pass --apply
ok "the handoff request is sent once" not_logged '^send'
STUB_READ=$(screen 240) STUB_GET=$(get live working 5) watch pass --apply
ok "a context under the cap is left alone" not_logged '^send'
# Pi's footer shows the window percent, not "ctx NNNk": 26.3%/1.0M is 263k.
STUB_READ=$(printf '  repo main\n  26.3%%/1.0M  model\n') STUB_GET=$(get live working 5) watch pass
ok "a Pi footer past the cap is read as 263k" grep -q 'would ask for a handoff (context 263k' "$T/out"

# handover: a fresh session in the old one's folder, space and tab, with its command and the handoff; the old one
# leaves the watch only once the fresh one has started.
touch "$T/handoff.md"
fg=$(jq -nc '{state:"live", cwd:"/shell", foreground:{argv:["claude","--permission-mode","x","Continue the work from the handoff at /old.md. Read it first. This session is on the practice watch."], cwd:"/repo"},
  labels:{watch:"waits", "herdr.space":"sp1", "herdr.tab":"tb1"}}')
STUB_GET=$fg watch handover "$T/handoff.md" t7
ok "a handover dry run starts nothing" not_logged '^run'
STUB_GET=$fg watch handover "$T/handoff.md" t7 --apply
ok "handover starts the fresh session as the lead, with only the new handoff" logged "^run --json --bg --no-parent --cwd /repo --label watch=on --label lead=1 --label watch.gen=1 --label herdr.space=sp1 --label herdr.tab=tb1 --label lead.from=t7 -- claude --permission-mode x Continue the work from the handoff at $T/handoff.md. Read it first. This session is on the practice watch.$"
ok "handover takes the old session off the watch and the lead, and marks it old" logged '^label t7 watch= watch.nudges= watch.alerted= watch.handoff= lead= watch.old=1$'
# The old session's workers, and those that already reported to it, now report to the fresh one (#331).
STUB_LS_LIVE='{"terminals":[{"address":"t9","parent":"t7"},{"address":"t5","parent":"t3"}]}' STUB_LS_LEADTO='{"terminals":[{"address":"t4"}]}' \
  STUB_GET=$fg watch handover "$T/handoff.md" t7 --apply
ok "handover points the old session's workers at the fresh one" logged '^label t9 lead.to=t8$'
ok "handover moves workers that reported to the old session" logged '^label t4 lead.to=t8$'
ok "handover leaves another lead's workers alone" not_logged '^label t5'
STUB_RUN_FAIL=1 STUB_GET=$fg watch handover "$T/handoff.md" t7 --apply
ok "a failed start leaves the old session on the watch" not_logged '^label t7'
ok "a failed start says so" grep -q 'did not start the fresh session' "$T/out"
# The old session's own launch prompt and a resume stay behind; its options and their values go with it. A line of the
# prompt that starts with - broke the 09:03 handover of 13 Nov: claude read it as an unknown option and exited.
launched=$(jq -nc '{state:"live", foreground:{argv:["claude","--model","sonnet","--permission-mode","bypassPermissions","--resume","abc-123","Plan Sitrep Live as a program.","- The spec (draft 4): x"], cwd:"/repo"}, labels:{}}')
STUB_GET=$launched STUB_GET_t8='{"state":"live"}' watch handover "$T/handoff.md" t7 --apply
ok "handover keeps the options and their values, and drops the old prompt and the resume" logged "^run --json --bg --no-parent --cwd /repo --label watch=on --label lead=1 --label watch.gen=1 --label lead.from=t7 -- claude --model sonnet --permission-mode bypassPermissions Continue the work from the handoff at $T/handoff.md. Read it first. This session is on the practice watch.$"
STUB_GET=$launched STUB_GET_t8='{"state":"finished","exit_code":1}' STUB_READ="error: unknown option '- The spec'" watch handover "$T/handoff.md" t7 --apply
ok "a fresh session that dies at start leaves the old session on the watch" not_logged '^label t7'
ok "a fresh session that dies at start says so, with what it said" grep -q "did not stay up.*t7 stays on the watch" "$T/out"
ok "the dead start's own words are shown" grep -q "unknown option" "$T/out"
# handover stops the old agent's leftover shells (bash -c source .../shell-snapshots/...) and their trees, by PID, and only those:
# not the shell the handover runs in, not a --keep one, not an unrelated process.
mkdir "$T/shell-snapshots"
mkfifo "$T/go"
printf 'sleep 300 &\n' >"$T/shell-snapshots/a.sh"
printf 'bash -c "sleep 302; :" &\n' >"$T/shell-snapshots/b.sh"
cat >"$T/shell-snapshots/c.sh" <<EOF
sleep 1
export PATH=$T/bin:\$PATH STUB_LOG=$T/log STUB_ALERTS=$T/alerts STUB_LS='$LS' XDG_RUNTIME_DIR=$T WATCH_START_WAIT=0 STUB_GET_t8='{"state":"live"}'
export STUB_GET=\$(jq -nc --argjson p "\$AG" '{state:"live",cwd:"/repo",foreground:{pid:\$p,argv:["claude"]},labels:{}}')
$DIR/practice-watch handover $T/handoff.md t7 --keep "\$(pgrep -P "\$AG" -f 'a\.sh')" --apply >$T/out2 2>&1
touch $T/c.done
EOF
cat >"$T/agent.sh" <<EOF
export AG=\$\$
for x in a b; do bash -c "source $T/shell-snapshots/\$x.sh; wait" & done
read -r <$T/go
bash -c "source $T/shell-snapshots/c.sh; wait" &
wait
EOF
sleep 301 &
U=$!
bash "$T/agent.sh" &
AGENT=$!
sleep 1
A=$(pgrep -P "$AGENT" -f 'a\.sh') B=$(pgrep -P "$AGENT" -f 'b\.sh') AS=$(pgrep -P "$A") BS=$(pgrep -P "$B")
BG=$(pgrep -P "$BS")
STUB_GET=$(jq -nc --argjson p "$AGENT" '{state:"live",cwd:"/repo",foreground:{pid:$p,argv:["claude"]},labels:{}}') watch handover "$T/handoff.md" t7
ok "a handover dry run lists the leftover shells" grep -q "would stop $A: .*bash -c source .*a.sh" "$T/out"
ok "a handover dry run stops nothing" kill -0 "$A" "$B" "$AS" "$BS"
echo >"$T/go"
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
  [[ -e $T/c.done ]] && break
  sleep 0.5
done
ok "handover stops a leftover shell" grep -q "stopped $B: " "$T/out2"
ok "handover stops the shell, its child and its grandchild" bash -c 'for p; do st=$(ps -o stat= -p "$p" 2>/dev/null | tr -d " "); [[ -z $st || $st == Z* ]] || exit 1; done' _ "$B" "$BS" "$BG"
ok "handover keeps a --keep tree" kill -0 "$A" "$AS"
ok "handover leaves an unrelated process alone" kill -0 "$U"
ok "handover leaves its own shell running" test -e "$T/c.done"
pkill -P "$A"
pkill -P "$AGENT"
kill "$A" "$AGENT" "$U" 2>/dev/null || true

# Handover generation cap: WATCH_MAX_HANDOVERS (default 3) stops unbounded handover loops.
rm -f "$T/alerts"
STUB_READ=$(screen 260) STUB_GET=$(get live working 5 '{"watch.gen":"3"}') watch pass --apply
ok "pass alerts max-handovers instead of asking for another handoff" not_logged '^send'
ok "pass fires one max-handovers alert" alerts 1
ok "pass records watch.alerted=max-handovers@3" logged '^label t7 watch.alerted=max-handovers@3$'
STUB_READ=$(screen 260) STUB_GET=$(get live working 5 '{"watch.gen":"3","watch.alerted":"max-handovers@3"}') watch pass --apply
ok "max-handovers alert fires only once" alerts 1
capped=$(jq -nc '{state:"live", foreground:{argv:["claude"], cwd:"/repo"}, labels:{"watch.gen":"3"}}')
STUB_GET=$capped watch handover "$T/handoff.md" t7 --apply
ok "handover --apply refuses at generation cap" not_logged '^run'
ok "handover --apply refusal names the cap" grep -q 'handover generation 3 reached cap 3' "$T/out"
STUB_GET=$capped STUB_GET_t8='{"state":"live"}' watch handover "$T/handoff.md" t7 --force --apply
ok "handover --apply --force overrides the cap and bumps watch.gen" logged '--label watch.gen=4'

# Pi leads. Pi's options differ: a value option keeps its value, a resume option goes with its id, and an option Pi is not
# known to take (an extension's) refuses the handover. Its tool shells look like its other children, so none is stopped.
pi_argv() { jq -nc --argjson a "$1" --argjson p "${2:-null}" '{state:"live", foreground:{argv:$a, cwd:"/repo", pid:$p}, labels:{}}'; }
STUB_GET=$(pi_argv '["/x/pi","--model","m","-c","--session","abc","--no-session","Old prompt","- a line"]') STUB_GET_t8='{"state":"live"}' watch handover "$T/handoff.md" t7 --apply
ok "a Pi handover keeps its options and values, drops the resume and the old prompt" logged "^run --json --bg --no-parent --cwd /repo --label watch=on --label lead=1 --label watch.gen=1 --label lead.from=t7 -- /x/pi --model m --no-session Continue the work from the handoff at $T/handoff.md. Read it first. This session is on the practice watch.$"
STUB_GET=$(pi_argv '["/x/pi","--pstack-depth","2"]') watch handover "$T/handoff.md" t7 --apply
ok "a Pi handover with an option Pi is not known to take is refused, naming it" grep -q 'option --pstack-depth is not one' "$T/out"
ok "a refused Pi handover says the old session stays" grep -q 't7 stays on the watch' "$T/out"
ok "a refused Pi handover starts nothing and leaves the old session on the watch" not_logged '^run\|^label t7'
bash -c 'sleep 303 & wait' &
PIAG=$!
sleep 0.5
PIC=$(pgrep -P "$PIAG")
STUB_GET=$(pi_argv '["/x/pi"]' "$PIAG") STUB_GET_t8='{"state":"live"}' watch handover "$T/handoff.md" t7 --apply
ok "a Pi handover lists its leftover children by PID and stops none" grep -q "not stopped.*$PIC: sleep 303" "$T/out"
ok "a Pi handover leaves its children running" kill -0 "$PIC"
kill "$PIC" "$PIAG" 2>/dev/null || true

# An old session (from a handover) closes once it has been idle for WATCH_CLOSE_H hours (default 3), and not while a
# terminal it started still runs. t7 is the watched lead; t5 is the old one.
old() { jq -nc --argjson ms "$((now - $1 * 60000))" '{address:"t5", state:"live", status:{state:"done"}, status_ms:$ms, labels:{"watch.old":"1"}}'; }
OLD='{"terminals":[{"address":"t5"}]}' ALL='{"terminals":[{"address":"t7"},{"address":"t5"}]}'
STUB_LS_OLD=$OLD STUB_LS_LIVE=$ALL STUB_GET_t5=$(old 200) STUB_GET=$(get live working 1) watch pass --apply
ok "an old session idle for 3 hours closes" logged '^kill t5$'
ok "a closed session is removed, which closes its pane" logged '^rm t5$'
STUB_LS_OLD=$OLD STUB_LS_LIVE=$ALL STUB_GET_t5=$(old 100) STUB_GET=$(get live working 1) watch pass --apply
ok "an old session idle for less stays open" not_logged '^kill'
STUB_LS_OLD=$OLD STUB_LS_LIVE=$ALL STUB_GET_t5=$(old 200) STUB_GET=$(get live working 1 | jq -c '.parent="t5"') watch pass --apply
ok "an old session with a live worker stays open" not_logged '^kill'
STUB_LS_OLD=$OLD STUB_LS_LIVE=$ALL STUB_GET_t5=$(old 200) STUB_GET=$(get live working 1) watch pass
ok "a dry run closes nothing" not_logged '^kill'
ok "a dry run says what it would close" grep -q 't5: would close' "$T/out"

# on, waits and off set the labels on the named terminal.
watch on t7
ok "on watches, resets the counts and marks the lead" logged '^label t7 watch=on watch.nudges=0 watch.alerted= watch.handoff= lead=1 watch.old= watch.pid=$'
rm -f "$T/alerts"
STUB_GET=$(get live "done" 5 '{"watch":"waits"}') watch waits t7
ok "waits stops the nudges" logged '^label t7 watch=waits$'
ok "waits alerts once when WATCH_ALERT_CMD is set" alerts 1
wkey=$(grep -o 'watch.alerted=waits@[^ ]*' "$T/log" | head -1 | cut -d= -f2)
ok "waits records watch.alerted=waits@<status_ms>" test -n "$wkey"
# pass alerts once for watch=waits terminals not yet alerted, and stays quiet once alerted.
rm -f "$T/alerts"
LS='{"terminals":[]}' STUB_LS_WAITS='{"terminals":[{"address":"t7"}]}' STUB_GET=$(get live "done" 5 '{"watch":"waits"}') watch pass --apply
ok "pass alerts a watch=waits terminal once" alerts 1
ok "pass records waits@<status_ms> alert label" logged "^label t7 watch.alerted=$wkey$"
LS='{"terminals":[]}' STUB_LS_WAITS='{"terminals":[{"address":"t7"}]}' STUB_GET=$(get live "done" 5 "{\"watch\":\"waits\",\"watch.alerted\":\"$wkey\"}") watch pass --apply
ok "pass does not re-alert an already alerted watch=waits terminal" alerts 1
watch off t7
ok "off sets watch=off, so a pass does not watch it again, and keeps the lead" logged '^label t7 watch=off watch.nudges= watch.alerted= watch.handoff=$'

# status prints a clean status string and nudge count instead of a raw JSON object.
LS='{"terminals":[{"address":"t7","state":"live","status":{"state":"idle"},"labels":{"watch":"on","watch.nudges":"3"},"cwd":"/repo"}]}' \
  STUB_LS_WAITS='{"terminals":[{"address":"t8","state":"live","status":"working","labels":{"watch":"waits"},"cwd":"/repo2"}]}' \
  watch status
ok "status formats object status and nudge count" grep -q $'^t7\twatch=on\tlive\tidle\tnudges=3\t/repo$' "$T/out"
ok "status formats string status and default nudge count" grep -q $'^t8\twatch=waits\tlive\tworking\tnudges=0\t/repo2$' "$T/out"

# Auto-adoption is opt-in (WATCH_AUTO_ADOPT=0 by default): unlabelled panes are left alone unless WATCH_AUTO_ADOPT=1.
# With WATCH_AUTO_ADOPT=1, a pass watches each live top-level claude or pi session that has no watch label, as the lead.
# One that opted out (watch=off), a worker (it has a parent), a plain shell, a codex session and an old session are left alone.
term() { jq -nc --arg a "$1" --arg p "$2" --arg prog "$3" --argjson l "$4" --arg pid "${5-}" '{address:$a, state:"live", parent:(if $p == "" then null else $p end), foreground:({argv:[$prog, "--x"]} + (if $pid == "" then {} else {pid:($pid | tonumber)} end)), status:{state:"working"}, labels:$l}'; }
export STUB_LS_LIVE='{"terminals":[{"address":"a1"},{"address":"a2"},{"address":"a3"},{"address":"a4"},{"address":"a5"},{"address":"a6"},{"address":"a7"},{"address":"a8"},{"address":"a9"}]}'
export STUB_GET_a1 STUB_GET_a2 STUB_GET_a3 STUB_GET_a4 STUB_GET_a5 STUB_GET_a6 STUB_GET_a7 STUB_GET_a8 STUB_GET_a9
STUB_GET_a1=$(term a1 "" /opt/claude/claude '{}')
STUB_GET_a2=$(term a2 "" claude '{"watch":"off"}')
STUB_GET_a3=$(term a3 t1 claude '{}')
STUB_GET_a4=$(term a4 "" /usr/bin/bash '{}')
STUB_GET_a5=$(term a5 "" claude '{"watch.old":"1"}')
# The label belongs to the pane: an agent restarted there (a new pid) is not bound by the old session's watch=off.
STUB_GET_a6=$(term a6 "" claude '{"watch":"off","watch.pid":"100"}' 200)
STUB_GET_a7=$(term a7 "" claude '{"watch":"off","watch.pid":"200"}' 200)
STUB_GET_a8=$(term a8 "" claude '{"watch":"waits"}' 300)
STUB_GET_a9=$(term a9 "" codex '{}')
STUB_GET=$(get live working 1) watch pass --apply
ok "default WATCH_AUTO_ADOPT=0 leaves unlabelled panes alone" not_logged '^label a[1-9] '
WATCH_AUTO_ADOPT=1 STUB_GET=$(get live working 1) watch pass
ok "a dry run says it would watch a new top-level session" grep -q 'a1: would watch it as the lead' "$T/out"
ok "a dry run sets no label" not_logged '^label'
WATCH_AUTO_ADOPT=1 STUB_GET=$(get live working 1) watch pass --apply
ok "a new top-level agent session is watched as the lead" logged '^label a1 watch=on watch.nudges=0 watch.alerted= watch.handoff= lead=1 watch.pid=$'
ok "an opted-out session, a worker, a shell and an old session are not" not_logged '^label a[2-5] '
ok "an agent restarted in an opted-out pane is watched, with its own pid" logged '^label a6 watch=on watch.nudges=0 watch.alerted= watch.handoff= lead=1 watch.pid=200$'
ok "the same agent that opted out stays out" not_logged '^label a7 '
ok "a labelled pane with no pid gets the current one and keeps its label" logged '^label a8 watch.pid=300$'
ok "a top-level codex session is not auto-adopted" not_logged '^label a9 '
unset STUB_LS_LIVE STUB_GET_a1 STUB_GET_a2 STUB_GET_a3 STUB_GET_a4 STUB_GET_a5 STUB_GET_a6 STUB_GET_a7 STUB_GET_a8 STUB_GET_a9

# A pass watches a live top-level Pi session too when WATCH_AUTO_ADOPT=1.
WATCH_AUTO_ADOPT=1 STUB_LS_LIVE='{"terminals":[{"address":"p1"}]}' STUB_GET=$(get live working 1) STUB_GET_p1=$(term p1 "" /opt/pi/pi '{}') watch pass --apply
ok "a top-level Pi session is watched as the lead" logged '^label p1 watch=on watch.nudges=0 watch.alerted= watch.handoff= lead=1 watch.pid=$'

# Antigravity (agy): '>' input box with '? for shortcuts' footer is accepted when empty and refused on draft.
# Telemetry comes from the live process's transcript (/proc/<pid>/fd -> presence/<id>.lock -> transcript.jsonl);
# handoff triggers at WATCH_AGY_MAX_CHECKPOINTS (default 3), never on screen-scraped ctx or turn count by default.
agy_box() { printf '%s\n> %s\n%s\n? for shortcuts                                                auto · Model · medium\n' "$rule" "${1-}" "$rule"; }
agy_get() { jq -nc --arg s "$1" --argjson ms "$((now - $2 * 60000))" --argjson t "$3" --argjson p "$4" --argjson l "${5:-{\}}" \
  '{address:"t7", state:"live", status:{app:"antigravity", state:$s}, status_ms:$ms, turn:$t, cwd:"/repo", foreground:{argv:["/usr/bin/agy"], pid:$p}, labels:({watch:"on"} + $l)}'; }
mkdir -p "$T/proc/4242/fd" "$T/agy/presence" "$T/agy/brain/conv-1/.system_generated/logs"
ln -s "$T/agy/presence/conv-1.lock" "$T/proc/4242/fd/85"
agy_tx="$T/agy/brain/conv-1/.system_generated/logs/transcript.jsonl"
# 2 checkpoints + 480k context + 60 turns: under the 3-checkpoint cap, no handover even with literal "ctx 300k" on screen.
cat >"$agy_tx" <<'EOF'
{"type":"PLANNER_RESPONSE","input_tokens":5000,"cache_read_tokens":505000}
{"type":"CHECKPOINT","input_tokens":10000,"cache_read_tokens":500000,"output_tokens":7500}
{"type":"PLANNER_RESPONSE","input_tokens":4000,"cache_read_tokens":504000}
{"type":"CHECKPOINT","input_tokens":9000,"cache_read_tokens":501000,"output_tokens":8000}
{"type":"PLANNER_RESPONSE","input_tokens":3000,"cache_read_tokens":477000}
123
{"truncated_partial_line":
EOF
STUB_READ="$(printf 'ctx 300k in chat text\n')$(agy_box '')" STUB_GET=$(agy_get "done" 5 60 4242) \
WATCH_PROC_ROOT="$T/proc" WATCH_AGY_DIR="$T/agy" watch pass --apply
ok "Antigravity under checkpoint cap gets no handover (even at 480k ctx, 60 turns, and screen ctx 300k)" not_logged '^send t7'
# String .status (as returned by hc ls) still identifies Antigravity via argv[0] and does not fall back to screen-scraped ctx.
agy_str_status=$(jq -nc --argjson ms "$((now - 5 * 60000))" '{address:"t7", state:"live", status:"done", status_ms:$ms, turn:10, cwd:"/repo", foreground:{argv:["/usr/bin/agy"], pid:4242}, labels:{watch:"on"}}')
STUB_READ="$(printf 'ctx 300k in chat text\n')$(agy_box '')" STUB_GET=$agy_str_status \
WATCH_PROC_ROOT="$T/proc" WATCH_AGY_DIR="$T/agy" watch pass --apply
ok "Antigravity with string status is still recognised and ignores screen ctx 300k" not_logged '^send t7'
# WATCH_AGY_TURNS does not override live transcript metrics below the checkpoint cap.
STUB_READ=$(agy_box '') STUB_GET=$(agy_get "done" 5 60 4242) \
WATCH_PROC_ROOT="$T/proc" WATCH_AGY_DIR="$T/agy" WATCH_AGY_TURNS=40 watch pass --apply
ok "WATCH_AGY_TURNS stays a fallback when live transcript metrics are under checkpoint cap" not_logged '^send t7'
# status reports live Antigravity ctx and checkpoint count alongside the standard columns.
LS='{"terminals":[{"address":"t7","agent":"antigravity","state":"live","status":"done","cwd":"/repo"}]}' \
  STUB_GET_t7=$(agy_get "done" 5 60 4242 '{"watch.nudges":"2"}') \
  WATCH_PROC_ROOT="$T/proc" WATCH_AGY_DIR="$T/agy" watch status
ok "status appends live Antigravity ctx and checkpoint count" grep -q $'^t7\twatch=on\tlive\tdone\tnudges=2\t/repo\tctx=480k\tckpt=2$' "$T/out"
# CHECKPOINT as the final entry reports post-compaction output_tokens (9k), not pre-compaction input_tokens (512k).
printf '{"type":"CHECKPOINT","input_tokens":8000,"cache_read_tokens":504000,"output_tokens":9200}\n' >>"$agy_tx"
LS='{"terminals":[{"address":"t7","agent":"antigravity","state":"live","status":"done","cwd":"/repo"}]}' \
  STUB_GET_t7=$(agy_get "done" 5 60 4242 '{"watch.nudges":"2"}') \
  WATCH_PROC_ROOT="$T/proc" WATCH_AGY_DIR="$T/agy" watch status
ok "status reports post-compaction size when CHECKPOINT is the final transcript entry" grep -q $'^t7\twatch=on\tlive\tdone\tnudges=2\t/repo\tctx=9k\tckpt=3$' "$T/out"
# At 3 checkpoints (default cap), a one-shot checkpoint handoff request is sent and labelled watch.handoff=3c.
printf '{"type":"PLANNER_RESPONSE","input_tokens":2000,"cache_read_tokens":158000}\n' >>"$agy_tx"
STUB_READ=$(agy_box '') STUB_GET=$(agy_get "done" 5 60 4242) \
WATCH_PROC_ROOT="$T/proc" WATCH_AGY_DIR="$T/agy" watch pass --apply
ok "Antigravity at 3 checkpoints gets a handoff request" logged '^send t7 \[practice-watch\] This session has auto-compacted 3 times (cap 3; current context 160k tokens)'
ok "Antigravity checkpoint handoff records watch.handoff=3c" logged '^label t7 watch.handoff=3c$'
STUB_READ=$(agy_box 'draft text') STUB_GET=$(agy_get "done" 5 60 4242) \
WATCH_PROC_ROOT="$T/proc" WATCH_AGY_DIR="$T/agy" watch pass --apply
ok "an Antigravity draft blocks the handoff send" not_logged '^send t7'
STUB_READ=$(agy_box '') STUB_GET=$(agy_get "done" 5 60 4242) \
WATCH_PROC_ROOT="$T/proc" WATCH_AGY_DIR="$T/agy" WATCH_AGY_MAX_CHECKPOINTS=0 watch pass --apply
ok "WATCH_AGY_MAX_CHECKPOINTS=0 disables checkpoint handover" not_logged '^send t7'
# Opt-in WATCH_AGY_TURNS fallback still triggers when explicitly enabled.
STUB_READ=$(agy_box '') STUB_GET=$(agy_get "done" 5 45 999999) \
WATCH_PROC_ROOT="$T/proc" WATCH_AGY_DIR="$T/agy" WATCH_AGY_TURNS=40 watch pass --apply
ok "opt-in WATCH_AGY_TURNS triggers turn-cap handoff when enabled" logged '^send t7 \[practice-watch\] This session is at turn 45, past the 40-turn cap'
ok "opt-in turn-cap handoff records watch.handoff=45t" logged '^label t7 watch.handoff=45t$'

# Handover falls back to PATH when hc run fails because the old session's versioned argv[0] path disappeared after an upgrade.
printf '#!/bin/bash\nexit 0\n' >"$T/bin/agy"
chmod +x "$T/bin/agy"
printf 'handoff notes\n' >"$T/handoff.md"
STUB_RUN_FAIL_RE='/gone/old-version/agy' STUB_GET=$(jq -nc '{address:"t7", state:"live", status:{app:"antigravity", state:"done"}, cwd:"/repo", space:"s1", tab:"1", foreground:{pid:999999, argv:["/gone/old-version/agy", "--model", "auto", "-i", "old handoff"]}, labels:{watch:"on", lead:"1"}}') \
STUB_GET_t8='{"state":"live"}' watch handover "$T/handoff.md" t7 --apply
ok "handover retries stale argv[0] via PATH with -i and drops old -i prompt" logged "-- $T/bin/agy --model auto -i Continue the work from the handoff at $T/handoff.md"

# watcherctl: a dry run writes nothing; install writes both units for the release export and refuses without it; uninstall removes them.
mkdir -p "$T/runner/current/watcher"
printf '#!/bin/bash\n' >"$T/runner/current/watcher/practice-watch"
chmod +x "$T/runner/current/watcher/practice-watch"
ctl() {
  rm -f "$T/log"
  env PATH="$T/bin:$PATH" STUB_LOG="$T/log" WATCHER_UNIT_DIR="$T/units" WATCHER_RUNNER_HOME="${RUNNER:-$T/runner}" "$DIR/watcherctl" "$@" >"$T/out" 2>&1
}
ctl install
ok "an install dry run writes nothing" test ! -e "$T/units"
ok "an install dry run leaves linger alone" not_logged '^enable-linger'
STUB_LINGER=yes ctl install --apply
ok "install leaves linger alone when it is already on" not_logged '^enable-linger'
ok "the service runs the release export" grep -qF "ExecStart=$T/runner/current/watcher/practice-watch pass --apply" "$T/units/practice-watch.service"
ok "the service fetches and checks out nothing" lacks ExecStartPre "$T/units/practice-watch.service"
RUNNER="$T/none" ctl install --apply && rc=0 || rc=$?
ok "install refuses when the watcher binary is missing" grep -q 'watcher binary not found' "$T/out"
ok "a refused install exits 1" test "$rc" = 1
ok "install writes the timer" grep -q '^OnUnitActiveSec=5min$' "$T/units/practice-watch.timer"
ctl install --apply
ok "install turns on linger, so the watcher runs after logout" logged "^enable-linger ${USER:-$(id -un)}\$"
ctl enable
ok "enable starts the timer" logged '^--user enable --now practice-watch.timer$'
ctl uninstall --apply
ok "uninstall removes both units" test ! -e "$T/units/practice-watch.service" -a ! -e "$T/units/practice-watch.timer"

echo "$RUN cases, $FAIL failed"
[[ $FAIL == 0 ]] && echo "all watcher tests pass"
((FAIL == 0))
