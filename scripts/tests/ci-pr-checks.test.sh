#!/usr/bin/env bash
# Tests for scripts/ci-pr-checks.sh in a scratch repo, with a stub curl that answers with a source branch.
#   scripts/tests/ci-pr-checks.test.sh
set -Eeuo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../.." && pwd)
root=$(mktemp -d "${TMPDIR:-/tmp}/ci-pr-checks-test.XXXXXX")
trap 'rm -rf -- "$root"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t.at.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t.at.invalid

mkdir -p "$root/bin" "$root/work/scripts" "$root/work/gates"
cp "$repo/scripts/ci-pr-checks.sh" "$repo/scripts/scrub-check.sh" "$root/work/scripts/"
cp "$repo/gates/block-branch-name.sh" "$root/work/gates/"
cat >"$root/bin/curl" <<'STUB'
#!/bin/sh
echo "[{\"sourceBranch\":\"$STUB_BRANCH\"}]"
STUB
chmod +x "$root/bin/curl"

cd "$root/work"
git init -q -b main
echo ok >a.txt
git add -A && git commit -q -m base
git update-ref refs/remotes/origin/main HEAD
git switch -q -c feat/1-x

# run <branch> <denylist text>: the exit code of the script for a PR whose source branch is <branch>.
run() {
  printf '%s\n' "$2" >"$root/denylist"
  PATH=$root/bin:$PATH STUB_BRANCH=$1 SCRUB_DENYLIST=$root/denylist ODEV_HOST=http://x ODEV_PROJECT=p ODEV_TOKEN=t \
    scripts/ci-pr-checks.sh 7 >/dev/null 2>&1 && echo 0 || echo $?
}
fail=0
expect() {
  if [[ $2 == "$3" ]]; then printf 'ok    %s\n' "$1"; else
    printf 'FAIL  %s: want %s, got %s\n' "$1" "$2" "$3"
    fail=1
  fi
}

expect 'a clean PR passes' 0 "$(run feat/1-x 'secretword')"
expect 'an empty denylist fails' 1 "$(run feat/1-x '')"
expect 'a blank denylist fails' 1 "$(run feat/1-x $'\n  \n')"
expect 'a denylist of only comments and blanks fails' 1 "$(run feat/1-x $'# only a comment\n\n   # another')"
expect 'a bad branch name fails' 1 "$(run my-branch 'secretword')"
echo 'has SecretWord in it' >b.txt
git add -A && git commit -q -m 'add b'
expect 'a denylist hit fails' 1 "$(run feat/1-x 'secretword')"
exit "$fail"
