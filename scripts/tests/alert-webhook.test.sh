#!/usr/bin/env bash
# Tests for scripts/alert-webhook.sh (dry-run default, format validation, --apply stub curl).
set -Eeuo pipefail
shopt -s inherit_errexit

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
script=$(cd -- "$here/.." && pwd)/alert-webhook.sh
tmp=$(mktemp -d "${TMPDIR:-/tmp}/alert-webhook-test.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT

# Dry run prints message and exits 0 without ALERT_WEBHOOK_URL
out=$("$script" "session waiting")
[[ $out == *"dry run"* && $out == *"session waiting"* ]] || {
  printf 'FAIL: dry run output: %s\n' "$out" >&2
  exit 1
}

# --apply without URL fails with exit 1
rc=0
"$script" --apply "hi" >/dev/null 2>&1 || rc=$?
((rc == 1)) || {
  printf 'FAIL: expected exit 1 without URL, got %d\n' "$rc" >&2
  exit 1
}

# --apply posts JSON payload via stub curl
cat >"$tmp/curl" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$@" >"$STUB_OUT"
STUB
chmod +x "$tmp/curl"
STUB_OUT="$tmp/args" PATH="$tmp:$PATH" ALERT_WEBHOOK_URL="https://example.invalid/hook" "$script" --apply "Needs you" >/dev/null
grep -q '"text":"Needs you"' "$tmp/args" || {
  printf 'FAIL: expected JSON payload in curl args\n' >&2
  cat "$tmp/args" >&2
  exit 1
}
printf 'ok    alert-webhook.sh (dry-run, validation, apply)\n'
