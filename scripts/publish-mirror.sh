#!/usr/bin/env bash
# Publishes the shareable practice to the public mirror: one snapshot commit for each release tag.
#   scripts/publish-mirror.sh [--apply] [--paths <file>] <mirror url or path>
# Run it in a clone of the practice repo with every tag. For each v<N>.<N>.<N> tag that the mirror lacks, in version
# order, it takes the tag's tree, keeps the paths that .mirror-paths allows, commits that as `Release <tag>` on top of
# the previous snapshot (the tag's date, a fixed author), runs scrub-check.sh on the commit and tags it. It refuses,
# and pushes nothing, when a snapshot holds a path under app/ or one that the list does not allow, when the scrub
# check fails or cannot run, or when a new tag is older than the mirror's newest. The push is the branch main as a
# fast-forward and the new v* tags: never --mirror, never a force, never a sitrep-live-v* tag.
# It publishes only tags whose commit is on origin/main (fetched fresh), and refuses an empty denylist, a gitlink and
# any binary blob that .mirror-binaries (lines `<blob sha> <path>`) does not list.
# A dry run (the default) builds and checks every snapshot in a scratch repo and pushes nothing.
# MIRROR_DEPLOY_KEY, when set, is the text of an SSH private key (a write deploy key on the mirror repo). It goes in
# through the environment, is written to a 0600 file in the scratch folder, and is never printed. MIRROR_KNOWN_HOSTS
# (a file of the host's keys) is then required: the host key is checked, never trusted on first use.
# The scrub check needs the denylist (SCRUB_DENYLIST, as scrub-check.sh says).
set -Eeuo pipefail
shopt -s inherit_errexit
trap 'printf "%s: line %d: %s exited %d\n" "${0##*/}" "$LINENO" "$BASH_COMMAND" "$?" >&2' ERR
die() {
  printf 'publish-mirror: %s\n' "$*" >&2
  exit 1
}

apply=0 paths='' binaries='' trunk='' mirror=''
while (($#)); do
  case $1 in
    --apply) apply=1 ;;
    --paths)
      (($# > 1)) || die "$1 needs a value"
      shift
      paths=$1
      ;;
    --binaries)
      (($# > 1)) || die "$1 needs a value"
      shift
      binaries=$1
      ;;
    --main-ref)
      (($# > 1)) || die "$1 needs a value"
      shift
      trunk=$1
      ;;
    -*) die "unknown option $1" ;;
    *)
      [[ -z $mirror ]] || die "one mirror only"
      mirror=$1
      ;;
  esac
  shift
done
[[ -n $mirror ]] || die "usage: scripts/publish-mirror.sh [--apply] [--paths <file>] [--binaries <file>] [--main-ref <ref>] <mirror url or path>"
src=$(git rev-parse --show-toplevel) || die "not inside a git repository"
scrub=$(cd "$(dirname "$0")" && pwd)/scrub-check.sh
[[ -n $paths ]] || paths=$src/.mirror-paths
[[ -f $paths ]] || die "no allowlist at $paths"
[[ -n $binaries ]] || binaries=$src/.mirror-binaries
[[ -f $binaries ]] || die "no binary manifest at $binaries"

# The denylist must hold an entry after the same normalisation as scrub-check.sh: an empty one passes everything.
denylist=${SCRUB_DENYLIST:-$HOME/.config/komputa/public-denylist.txt}
[[ -r $denylist ]] || die "no readable denylist at $denylist"
[[ -n $(sed -e 's/\r$//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^#/d' -e '/^$/d' -- "$denylist") ]] \
  || die "the denylist holds no entry; an empty one passes every snapshot"

# Only what is on main: a tag on another branch is never published.
if [[ -z $trunk ]]; then
  git fetch -q origin '+refs/heads/main:refs/remotes/origin/main' || die "cannot fetch origin/main"
  trunk=refs/remotes/origin/main
fi
git rev-parse --verify -q "$trunk^{commit}" >/dev/null || die "no such main ref: $trunk"

allow=() deny=()
while IFS= read -r line; do
  line=${line%%#*}
  line=${line#"${line%%[![:space:]]*}"}
  line=${line%"${line##*[![:space:]]}"}
  [[ -n $line ]] || continue
  if [[ $line == '!'* ]]; then deny+=("${line#!}"); else allow+=("$line"); fi
done <"$paths"
((${#allow[@]})) || die "the allowlist is empty"

# allowed <path>: true when an allow entry names the path or a folder above it and no ! entry does.
allowed() {
  local p=$1 e hit=1
  [[ $p != app && $p != app/* ]] || return 1
  for e in "${allow[@]}"; do
    e=${e%/}
    if [[ $p == "$e" || $p == "$e"/* ]]; then hit=0; fi
  done
  ((hit == 0)) || return 1
  for e in "${deny[@]}"; do
    e=${e%/}
    if [[ $p == "$e" || $p == "$e"/* ]]; then return 1; fi
  done
}
for e in "${allow[@]}"; do
  e=${e%/}
  [[ $e != app && $e != app/* && $e != . && $e != '' ]] || die "the allowlist names '$e': refused"
done

tags=$(git tag --list 'v*' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -V)
[[ -n $tags ]] || die "no v* release tags here"

scratch=$(mktemp -d "${TMPDIR:-/tmp}/publish-mirror.XXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
git init -q "$scratch/w"
w=(git -C "$scratch/w")
git rev-parse --path-format=absolute --git-common-dir | sed 's,$,/objects,' >"$scratch/w/.git/objects/info/alternates"

if [[ -n ${MIRROR_DEPLOY_KEY-} ]]; then
  (umask 077 && printf '%s\n' "$MIRROR_DEPLOY_KEY" >"$scratch/key")
  [[ -f ${MIRROR_KNOWN_HOSTS-} ]] || die "MIRROR_KNOWN_HOSTS must name a file of the host's keys"
  export GIT_SSH_COMMAND="ssh -i $scratch/key -o IdentitiesOnly=yes -o UserKnownHostsFile=$MIRROR_KNOWN_HOSTS -o StrictHostKeyChecking=yes -o BatchMode=yes"
fi

# What the mirror holds now: its tags, and its main.
existing=$(git ls-remote --tags -- "$mirror" 'refs/tags/v*' | sed -e 's,.*refs/tags/,,' -e '/\^{}$/d')
parent=$(git ls-remote -- "$mirror" refs/heads/main | cut -f1)
if [[ -n $parent ]]; then "${w[@]}" fetch -q -- "$mirror" refs/heads/main && parent=$("${w[@]}" rev-parse FETCH_HEAD); fi
newest=$(printf '%s\n' "$existing" | grep -E '^v' | sort -V | tail -1 || true)

export GIT_AUTHOR_NAME='Komputa Practice' GIT_AUTHOR_EMAIL=''
export GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL

built=()
for tag in $tags; do
  grep -qxF -- "$tag" <<<"$existing" && continue
  if [[ -n $newest && $(printf '%s\n%s\n' "$newest" "$tag" | sort -V | head -1) != "$newest" ]]; then
    die "$tag is older than the mirror's newest tag $newest; a snapshot cannot go in below it"
  fi
  commit=$(git rev-parse "$tag^{commit}")
  git merge-base --is-ancestor "$commit" "$trunk" || die "$tag is not on $trunk; nothing pushed"
  when=$(git log -1 --format=%cI "$commit")
  export GIT_AUTHOR_DATE=$when GIT_COMMITTER_DATE=$when
  # The snapshot's tree: the tag's entries that the list allows, in a scratch index.
  idx=$scratch/index
  rm -f -- "$idx"
  count=0
  while IFS= read -r -d '' rec; do
    path=${rec#*$'\t'}
    # shellcheck disable=SC2310 # allowed answers by status; a false is not an error
    if allowed "$path"; then
      [[ $rec != 160000\ * ]] || die "$tag: '$path' is a gitlink (submodule); refused"
      printf '%s\0' "$rec" >>"$scratch/entries"
      count=$((count + 1))
    fi
  done < <(git ls-tree -r -z --full-tree "$commit")
  [[ -f $scratch/entries ]] || die "$tag: no path is allowed"
  # ls-tree prints "mode type sha<TAB>path"; update-index takes "mode sha<TAB>path".
  sed -z 's/^\([0-9]*\) [a-z]* /\1 /' "$scratch/entries" | GIT_INDEX_FILE=$idx "${w[@]}" update-index -z --index-info
  rm -f -- "$scratch/entries"
  tree=$(GIT_INDEX_FILE=$idx "${w[@]}" write-tree)
  new=$("${w[@]}" commit-tree "$tree" ${parent:+-p "$parent"} -m "Release $tag")

  # The check on the finished commit, not on the filter: no path outside the list, none under app/.
  while IFS= read -r -d '' p; do
    # shellcheck disable=SC2310 # same
    allowed "$p" || die "$tag: the snapshot holds '$p', which the allowlist does not allow; nothing pushed"
  done < <("${w[@]}" ls-tree -r -z --name-only "$new")
  # The scrub check runs in the scratch repo, on the snapshot, with today's script and the denylist.
  rc=0
  (cd "$scratch/w" && "$scrub" --rev "$new") >"$scratch/scrub.out" 2>&1 || rc=$?
  if ((rc != 0)); then
    cat -- "$scratch/scrub.out" >&2
    die "$tag: the scrub check refused the snapshot (exit $rc); nothing pushed"
  fi
  # A binary blob must be listed by hash and path. Each step's status counts: git grep's 1 is "no match".
  for kind in a I; do
    rc=0
    "${w[@]}" grep -l -z "-$kind" -e '^' "$new" -- >"$scratch/g$kind" || rc=$?
    ((rc <= 1)) || die "$tag: a scan failed (exit $rc); nothing pushed"
    sort -z "$scratch/g$kind" >"$scratch/s$kind"
  done
  comm -z -23 "$scratch/sa" "$scratch/sI" >"$scratch/binary"
  while IFS= read -r -d '' p; do
    p=${p#"$new":}
    sha=$("${w[@]}" rev-parse "$new:$p")
    grep -qxF -- "$sha $p" "$binaries" || die "$tag: '$p' is a binary blob ($sha) that $binaries does not list; nothing pushed"
  done <"$scratch/binary"
  grep -i warning "$scratch/scrub.out" >&2 || true
  printf '%s: %d files, %s, scrub: %s\n' "$tag" "$count" "${new:0:12}" "$(tail -1 "$scratch/scrub.out")"
  if ((! apply)); then "${w[@]}" ls-tree -r --name-only "$new" | sed 's/^/  /'; fi
  "${w[@]}" update-ref "refs/tags/$tag" "$new"
  "${w[@]}" update-ref refs/heads/main "$new"
  parent=$new
  built+=("$tag")
done

if ((${#built[@]} == 0)); then
  echo "publish-mirror: the mirror has every release; nothing to do"
  exit 0
fi
if ((! apply)); then
  printf 'dry run; would push main and %d tag(s): %s\nadd --apply to do it\n' "${#built[@]}" "${built[*]}"
  exit 0
fi

refspecs=(refs/heads/main:refs/heads/main)
for t in "${built[@]}"; do refspecs+=("refs/tags/$t:refs/tags/$t"); done
"${w[@]}" push --atomic -- "$mirror" "${refspecs[@]}"
printf 'publish-mirror: pushed main and %d tag(s): %s\n' "${#built[@]}" "${built[*]}"
