#!/usr/bin/env bash
# Tests for skills/herdr/assets/stall-watch.sh with a stub hc on PATH.
#   scripts/tests/stall-watch.test.sh
set -Eeuo pipefail
shopt -s inherit_errexit
trap 'printf "%s: line %d: %s exited %d\n" "${0##*/}" "$LINENO" "$BASH_COMMAND" "$?" >&2' ERR

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
script=$(cd -- "$here/../.." && pwd)/skills/herdr/assets/stall-watch.sh
root=$(mktemp -d "${TMPDIR:-/tmp}/stall-watch-test.XXXXXX")
trap 'rm -rf -- "$root"' EXIT
mkdir -p "$root/bin"

cat >"$root/bin/hc" <<'STUB'
#!/bin/sh
case "$1" in
  ls)
    [ -n "${HC_LS_FAIL:-}" ] && exit 1
    printf '%s\n' "${HC_LS_JSON}"
    ;;
  get)
    printf '%s\n' "${HC_GET_JSON}"
    ;;
esac
STUB
chmod +x "$root/bin/hc"

fail=0
run_case() {
  local name=$1 want=$2 pat=$3 rc=0 out
  shift 3
  out=$(env PATH="$root/bin:$PATH" "$@" "$script" 2>&1) || rc=$?
  if [[ $rc == "$want" ]] && grep -qF -- "$pat" <<<"$out"; then
    printf 'ok    %s\n' "$name"
  else
    printf 'FAIL  %s (exit %s, want %s): %s\n' "$name" "$rc" "$want" "$out"
    fail=1
  fi
}

now=$(date +%s)
old_ms=$(((now - 600) * 1000))
fresh_ms=$(((now - 10) * 1000))

run_case "missing HC_TERMINAL_ID exits 2" 2 "needs an hc terminal" HC_TERMINAL_ID=""
run_case "no live children exits cleanly" 0 "no live children remain" \
  HC_TERMINAL_ID=t1 STALL_POLL=0 HC_LS_JSON='{"terminals":[{"address":"t2","parent":"t1","state":"exited"}]}'
run_case "stalled working child reports and exits 0" 0 "t2 has run one step for 10 min: npm test" \
  HC_TERMINAL_ID=t1 STALL_AFTER=300 STALL_POLL=0 \
  HC_LS_JSON='{"terminals":[{"address":"t2","parent":"t1","state":"live"}]}' \
  HC_GET_JSON="{\"status_ms\":$old_ms,\"status\":{\"state\":\"working\",\"msg\":\"npm test\"},\"reported\":false}"
run_case "idle unreported child reports and exits 0" 0 "t2 has been idle for 10 min without a report" \
  HC_TERMINAL_ID=t1 STALL_AFTER=300 STALL_POLL=0 \
  HC_LS_JSON='{"terminals":[{"address":"t2","parent":"t1","state":"live"}]}' \
  HC_GET_JSON="{\"status_ms\":$old_ms,\"status\":{\"state\":\"idle\",\"msg\":\"\"},\"reported\":false}"
run_case "repeated hc ls failure exits 1" 1 "hc ls failed 3 times" \
  HC_TERMINAL_ID=t1 STALL_POLL=0 HC_LS_FAIL=1
run_case "healthy child hits STALL_MAX and exits 1" 1 "reached STALL_MAX" \
  HC_TERMINAL_ID=t1 STALL_AFTER=300 STALL_POLL=1 STALL_MAX=0 \
  HC_LS_JSON='{"terminals":[{"address":"t2","parent":"t1","state":"live"}]}' \
  HC_GET_JSON="{\"status_ms\":$fresh_ms,\"status\":{\"state\":\"working\",\"msg\":\"ok\"},\"reported\":false}"

((fail == 0))
