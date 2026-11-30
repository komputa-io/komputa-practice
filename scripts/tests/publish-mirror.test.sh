#!/bin/bash
# Tests for scripts/publish-mirror.sh (risk R1: private content reaches the public mirror):
#   an allowlist that names app/ and a snapshot with a denylist hit are refused and push nothing;
#   a clean tag publishes without its app/ files. Nothing here touches a real remote.
#   scripts/tests/publish-mirror.test.sh
DIR=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
trap 'rm -rf -- "$T"' EXIT
FAIL=0
check() { # description, command that must succeed
  "${@:2}" || {
    echo "FAIL $1"
    FAIL=1
  }
}
# shellcheck disable=SC2329 # called through check
refused() { ! "$@" >/dev/null 2>&1; }
# shellcheck disable=SC2329 # same
empty() { test -z "$(git -C "$1" for-each-ref)"; }

printf 'PRIVATEWORD\n' >"$T/deny"
export SCRUB_DENYLIST="$T/deny"
printf 'rules/\napp/\n' >"$T/bad-paths"
printf 'rules/\n' >"$T/paths"
printf '' >"$T/bins"

git init -q -b main "$T/repo"
cd "$T/repo" || exit 1
git config user.email t@t && git config user.name t
mkdir rules app
echo clean >rules/a.md
echo code >app/x.ts
git add -A && git commit -q -m one && git tag v1.0.0
git init -q --bare "$T/mirror.git"

check "an allowlist that names app/ is refused" refused "$DIR/publish-mirror.sh" --apply --main-ref main --binaries "$T/bins" --paths "$T/bad-paths" "$T/mirror.git"
check "nothing pushed after the app/ refusal" empty "$T/mirror.git"

echo PRIVATEWORD >rules/b.md
git add -A && git commit -q -m two && git tag v1.1.0
check "a scrub hit is refused" refused "$DIR/publish-mirror.sh" --apply --main-ref main --binaries "$T/bins" --paths "$T/paths" "$T/mirror.git"
check "nothing pushed after the scrub refusal, not even the clean v1.0.0" empty "$T/mirror.git"

git tag -d v1.1.0 >/dev/null
check "a clean tag publishes" "$DIR/publish-mirror.sh" --apply --main-ref main --binaries "$T/bins" --paths "$T/paths" "$T/mirror.git" >/dev/null 2>&1
check "the mirror has the tag" git -C "$T/mirror.git" rev-parse -q --verify refs/tags/v1.0.0 >/dev/null
check "the snapshot holds rules/a.md only" test "$(git -C "$T/mirror.git" ls-tree -r --name-only v1.0.0)" = rules/a.md

# One row for each finding of the adversarial review (H, M1 to M4, Low). Each refusal leaves the tag off the mirror.
printf '' >"$T/bins"
pm=("$DIR/publish-mirror.sh" --apply --main-ref main --binaries "$T/bins" --paths "$T/paths" --binaries "$T/bins" --main-ref main)
# shellcheck disable=SC2329 # called through check
lacks() { ! git -C "$T/mirror.git" rev-parse -q --verify "refs/tags/$1" >/dev/null; }
newtag() { # newtag <tag> <commit message>: a commit on main with what the caller staged
  git add -A && git commit -q -m "$2" && git tag "$1"
}

git checkout -q -b side
echo side >rules/side.md
newtag v1.2.0 side
git checkout -q main
check "H: a tag off main is refused" refused "${pm[@]}" "$T/mirror.git"
check "H: and not pushed" lacks v1.2.0
git tag -d v1.2.0 >/dev/null

echo clean2 >rules/c.md
newtag v1.3.0 three
printf '# only a comment\n\n' >"$T/empty-deny"
check "M1: a denylist with no entry is refused" refused env SCRUB_DENYLIST="$T/empty-deny" "${pm[@]}" "$T/mirror.git"
check "M1: and not pushed" lacks v1.3.0

mkdir "$T/nocomm"
for f in /usr/bin/*; do [[ ${f##*/} == comm ]] || ln -s "$f" "$T/nocomm/"; done
check "M2: a scan tool that is missing is not a clean scan" refused env PATH="$T/nocomm" "$DIR/scrub-check.sh" --rev v1.3.0

ln -s PRIVATEWORD rules/link
newtag v1.4.0 four
check "M3: a symlink target with a denylist hit is refused" refused "${pm[@]}" "$T/mirror.git"
check "M3: and not pushed" lacks v1.4.0
git rm -q -f rules/link && git commit -q -m unlink && git tag -d v1.4.0 >/dev/null

printf '\000\001' >rules/img.bin
newtag v1.5.0 five
check "M4: a binary blob that the manifest lacks is refused" refused "${pm[@]}" "$T/mirror.git"
check "M4: and not pushed" lacks v1.5.0
git rm -q -f rules/img.bin && git commit -q -m nobin && git tag -d v1.5.0 >/dev/null

check "Low: a deploy key with no known_hosts file is refused" refused env MIRROR_DEPLOY_KEY=x "${pm[@]}" "$T/mirror.git"

# Gitlinks (submodules, mode 160000) under an allowed path must be refused and not pushed.
git update-index --add --cacheinfo "160000,$(git rev-parse HEAD),rules/sub"
git commit -q -m gitlink && git tag v1.6.0
check "a gitlink under an allowed path is refused" refused "${pm[@]}" "$T/mirror.git"
check "gitlink tag is not pushed" lacks v1.6.0
git rm -q --cached rules/sub && git commit -q -m nogitlink && git tag -d v1.6.0 >/dev/null

check "a missing option value is refused cleanly" refused "$DIR/publish-mirror.sh" --paths

exit "$FAIL"
