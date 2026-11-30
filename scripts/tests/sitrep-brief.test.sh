#!/usr/bin/env bash
# Tests for scripts/sitrep-brief.py (deterministic Markdown, JSON, --all-active, stub hc, and error handling).
set -Eeuo pipefail
shopt -s inherit_errexit

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
script=$(cd -- "$here/.." && pwd)/sitrep-brief.py
tmp=$(mktemp -d "${TMPDIR:-/tmp}/sitrep-brief-test.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT

repo=$tmp/sample
mkdir -p "$repo"
git -C "$repo" init -q -b main
git -C "$repo" config user.email "ci""@""example.invalid"
git -C "$repo" config user.name "CI"
git -C "$repo" config commit.gpgsign false
printf 'hello\n' >"$repo/README.md"
git -C "$repo" add README.md
git -C "$repo" commit -q -m "feat: initial commit"

# 1. Markdown brief for explicit --repo
out=$(env -i PATH="/usr/bin:/bin" python3 "$script" --since 24 --repo "$repo")
[[ $out == *"# Operator Brief"* && $out == *"## Waiting on you"* && $out == *"### sample"* && $out == *"feat: initial commit"* ]] || {
  printf 'FAIL: unexpected brief output:\n%s\n' "$out" >&2
  exit 1
}

# 2. JSON brief for explicit --repo
json_out=$(env -i PATH="/usr/bin:/bin" python3 "$script" --since 12 --repo "$repo" --json)
printf '%s' "$json_out" | jq -e '.since_hours == 12 and (.repositories | length == 1) and .repositories[0].name == "sample" and (.repositories[0].commits | length == 1)' >/dev/null || {
  printf 'FAIL: unexpected JSON brief output:\n%s\n' "$json_out" >&2
  exit 1
}

# 3. --all-active outside a git dir with no live terminals exits 0 cleanly
non_git=$tmp/empty
mkdir -p "$non_git"
empty_out=$(cd "$non_git" && env -i PATH="/usr/bin:/bin" ANTIGRAVITY_LS_ADDRESS="bad:notaport" ANTIGRAVITY_CSRF_TOKEN="tok" python3 "$script" --since 12 --all-active)
[[ $empty_out == *"No active repositories discovered."* ]] || {
  printf 'FAIL: --all-active outside git dir failed:\n%s\n' "$empty_out" >&2
  exit 1
}

# 4. --all-active with stub hc discovers live/waiting terminals and active repo
stub_bin=$tmp/bin
mkdir -p "$stub_bin"
cat >"$stub_bin/hc" <<EOF
#!/usr/bin/env bash
printf '{"terminals":[{"address":"t1","name":"lead-1","state":"live","status":{"state":"blocked"},"cwd":"%s","labels":{"lead":"1"}}]}\n' "$repo"
EOF
chmod +x "$stub_bin/hc"
hc_out=$(cd "$non_git" && env -i PATH="$stub_bin:/usr/bin:/bin" python3 "$script" --since 24 --all-active --json)
printf '%s' "$hc_out" | jq -e '(.waiting | length == 1) and .waiting[0].address == "t1" and .waiting[0].reason == "blocked" and (.repositories | length == 1) and .repositories[0].name == "sample"' >/dev/null || {
  printf 'FAIL: stub hc --all-active output unexpected:\n%s\n' "$hc_out" >&2
  exit 1
}

# 5. --json and --post are mutually exclusive
if env -i PATH="/usr/bin:/bin" python3 "$script" --repo "$repo" --json --post >/dev/null 2>&1; then
  printf 'FAIL: expected --json --post to fail\n' >&2
  exit 1
fi

printf 'ok    sitrep-brief.py (markdown, json, --all-active, stub hc, and error handling pass)\n'
