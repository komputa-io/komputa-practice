#!/usr/bin/env bash
# Validates a branch name against Komputa's <kind>/<name> rule (used by CI and git hooks).
#   scripts/check-branch-name.sh <branch-name>
# Kinds: feat, fix, docs, refactor, chore, perf, test, ci, prune.
# feat/ and fix/ branches must start with an issue number (<kind>/<N>-<slug>) unless
# KOMPUTA_ALLOW_UNNUMBERED_BRANCH=1. Default/release branches (main, master) pass.
# Exit 0: valid. 1: invalid. 2: usage error.
set -Eeuo pipefail
shopt -s inherit_errexit

(($# == 1)) && [[ -n $1 ]] || {
  printf 'usage: scripts/check-branch-name.sh <branch-name>\n' >&2
  exit 2
}
branch=$1

case $branch in
  main | master | HEAD) exit 0 ;;
esac

if [[ ! $branch =~ ^(feat|fix|docs|refactor|chore|perf|test|ci|prune)/[a-z0-9][a-z0-9._-]*$ ]]; then
  printf 'check-branch-name: %s is not <kind>/<name> (kinds: feat fix docs refactor chore perf test ci prune)\n' "$branch" >&2
  exit 1
fi
if [[ ${KOMPUTA_ALLOW_UNNUMBERED_BRANCH:-0} != 1 && $branch =~ ^(feat|fix)/ && ! $branch =~ ^(feat|fix)/[0-9]+-[a-z0-9] ]]; then
  printf 'check-branch-name: %s must start with its issue number (<kind>/<N>-<slug>)\n' "$branch" >&2
  exit 1
fi
exit 0
