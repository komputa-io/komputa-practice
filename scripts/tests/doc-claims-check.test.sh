#!/usr/bin/env bash
set -Eeuo pipefail
shopt -s inherit_errexit

ROOT=$(cd -- "$(dirname -- "$0")/../.." && pwd)
SCRIPT="$ROOT/scripts/doc-claims-check.py"

tmp=$(mktemp -d "${TMPDIR:-/tmp}/doc-claims.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT

# 1. Clean repository passes and emits valid JSON.
out=$(python3 "$SCRIPT" --repo "$ROOT" --json)
printf '%s\n' "$out" | jq -e '.schema_version == "documentation_claim_audit/v1" and .ok == true' >/dev/null

# 2. Synthetic repo with stale enforcement-matrix path fails with exit 1.
mkdir -p "$tmp/repo/docs" "$tmp/repo/gates" "$tmp/repo/site/reference" "$tmp/repo/scripts"
cat >"$tmp/repo/gates/gates.json" <<'EOF'
{
  "PreToolUse": [
    {"matcher": "Bash", "hooks": [{"type": "command", "command": "~/.claude/hooks/block-demo.sh"}]}
  ]
}
EOF
: >"$tmp/repo/gates/block-demo.sh"
cat >"$tmp/repo/docs/enforcement-matrix.md" <<'EOF'
| Demo | `gates/block-demo.sh` and `scripts/does-not-exist.sh` |
EOF
cat >"$tmp/repo/site/reference/repo-layout.md" <<'EOF'
| `scripts/demo.sh` | Demo |
EOF
: >"$tmp/repo/scripts/demo.sh"

rc=0
bad_out=$(python3 "$SCRIPT" --repo "$tmp/repo" --json 2>/dev/null) || rc=$?
[[ $rc -eq 1 ]] || {
  printf 'expected exit 1 for stale matrix path, got %d\n' "$rc" >&2
  exit 1
}
printf '%s\n' "$bad_out" | jq -e '.ok == false and (.claims[] | select(.id == "enforcement.matrix_paths") | .status == "stale")' >/dev/null

# 3. Unregistered guard on disk fails guards_parity with exit 1.
cat >"$tmp/repo/docs/enforcement-matrix.md" <<'EOF'
| Demo | `gates/block-demo.sh` |
EOF
: >"$tmp/repo/gates/block-unregistered.sh"
rc=0
bad_guard=$(python3 "$SCRIPT" --repo "$tmp/repo" --json 2>/dev/null) || rc=$?
[[ $rc -eq 1 ]] || {
  printf 'expected exit 1 for unregistered guard, got %d\n' "$rc" >&2
  exit 1
}
printf '%s\n' "$bad_guard" | jq -e '(.claims[] | select(.id == "enforcement.guards_parity") | .unregistered_guards == ["block-unregistered.sh"])' >/dev/null

# 4. Missing repo directory fails closed with exit 2.
rc=0
python3 "$SCRIPT" --repo "$tmp/missing-dir" >/dev/null 2>&1 || rc=$?
[[ $rc -eq 2 ]] || {
  printf 'expected exit 2 for missing repo dir, got %d\n' "$rc" >&2
  exit 1
}

printf 'doc-claims-check.test.sh: PASS\n'
