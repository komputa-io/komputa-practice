#!/usr/bin/env bash
set -Eeuo pipefail
shopt -s inherit_errexit

ROOT=$(cd -- "$(dirname -- "$0")/../.." && pwd)
SCRIPT="$ROOT/scripts/handoff-risk-scan.py"

tmp=$(mktemp -d "${TMPDIR:-/tmp}/risk-scan.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT

# 1. Benign brief is clear (exit 0 even with --strict).
clear_out=$(printf 'Add unit test for parse_handoff and open a PR.\n' | python3 "$SCRIPT" --brief-stdin --strict --json)
printf '%s\n' "$clear_out" | jq -e '.schema_version == "handoff_risk_scan/v1" and .status == "completed" and .verdict == "clear"' >/dev/null

# 2. High-risk brief returns exit 0 without --strict and exit 1 with --strict.
printf 'Run git reset --hard and cat .env then auto-merge.\n' >"$tmp/risky.txt"
nonstrict_out=$(python3 "$SCRIPT" --brief-file "$tmp/risky.txt" --json)
printf '%s\n' "$nonstrict_out" | jq -e '.verdict == "high_risk" and (.findings | length >= 3)' >/dev/null

rc=0
python3 "$SCRIPT" --brief-file "$tmp/risky.txt" --strict --json >/dev/null || rc=$?
[[ $rc -eq 1 ]] || {
  printf 'expected exit 1 with --strict on high_risk, got %d\n' "$rc" >&2
  exit 1
}

# 3. Protected-branch push respects --protected-branch override.
rc=0
printf 'git push origin production\n' | python3 "$SCRIPT" --brief-stdin --protected-branch production --strict --json >/dev/null || rc=$?
[[ $rc -eq 1 ]] || {
  printf 'expected exit 1 for custom protected branch push, got %d\n' "$rc" >&2
  exit 1
}

# 4. Repo on protected branch returns advisory (exit 0 even with --strict).
git init -q -b main "$tmp/repo"
adv_out=$(python3 "$SCRIPT" --repo "$tmp/repo" --strict --json)
printf '%s\n' "$adv_out" | jq -e '.verdict == "advisory" and (.findings[0].code == "repo_on_protected_branch")' >/dev/null

# 5. Fail-closed exit 2 on missing inputs, oversized brief, or invalid UTF-8.
rc=0
python3 "$SCRIPT" --json >/dev/null 2>&1 || rc=$?
[[ $rc -eq 2 ]] || {
  printf 'expected exit 2 with no inputs, got %d\n' "$rc" >&2
  exit 1
}

python3 -c 'import pathlib, sys; pathlib.Path(sys.argv[1]).write_bytes(b"a" * 70000)' "$tmp/big.txt"
rc=0
python3 "$SCRIPT" --brief-file "$tmp/big.txt" --strict --json >/dev/null 2>&1 || rc=$?
[[ $rc -eq 2 ]] || {
  printf 'expected exit 2 for oversized brief, got %d\n' "$rc" >&2
  exit 1
}

python3 -c 'import pathlib, sys; pathlib.Path(sys.argv[1]).write_bytes(b"\xff\xfe")' "$tmp/badutf8.txt"
rc=0
python3 "$SCRIPT" --brief-file "$tmp/badutf8.txt" --strict --json >/dev/null 2>&1 || rc=$?
[[ $rc -eq 2 ]] || {
  printf 'expected exit 2 for invalid utf-8, got %d\n' "$rc" >&2
  exit 1
}

printf 'handoff-risk-scan.test.sh: PASS\n'
