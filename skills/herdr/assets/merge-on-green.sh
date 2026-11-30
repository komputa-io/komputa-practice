#!/usr/bin/env bash
# Waits for a pull request's checks, then merges it (or, with --no-merge, sends the parent the agent's code-ready message).
# Supports GitHub (gh) and OneDev (odev); `odev project which --json` selects the forge.
#   merge-on-green.sh <pr> <head sha>
#   merge-on-green.sh --no-merge <pr> <head sha> <message file>
# Exit codes:
#   0: done (merge-ready or code-ready message sent)
#   1: a check failed
#   2: wrong arguments
#   3: a GitHub job was refused for billing (0 steps, <=3 s)
#   4: wait timed out
#   5: merge could not be queued/completed, PR became DIRTY/CONFLICTING/CLOSED, or message send failed
#   6: refused before merge (SHA mismatch or dirty tree)
set -Eeuo pipefail
shopt -s inherit_errexit
trap 'printf "%s: line %d: %s exited %d\n" "${0##*/}" "$LINENO" "$BASH_COMMAND" "$?" >&2' ERR

tmp_dir=$(mktemp -d "${TMPDIR:-/tmp}/merge-on-green.XXXXXX")
trap 'rm -rf -- "$tmp_dir"' EXIT

merge=1 msg=
if [[ ${1-} == --no-merge ]]; then
  merge=0
  shift
  (($# == 3)) || {
    printf 'usage: merge-on-green.sh --no-merge <pr number> <full head sha> <message file>\n' >&2
    exit 2
  }
  msg=$3
  [[ -n $msg && -f $msg ]] || {
    printf 'usage: merge-on-green.sh --no-merge <pr number> <full head sha> <message file>\n' >&2
    exit 2
  }
  set -- "$1" "$2"
fi
(($# == 2)) && [[ $1 =~ ^[0-9]+$ && $2 =~ ^[0-9a-f]{40}$ ]] || {
  printf 'usage: merge-on-green.sh [--no-merge ... <message file>] <pr number> <full head sha>\n' >&2
  exit 2
}
pr=$1 sha=$2
command -v jq >/dev/null || {
  printf 'merge-on-green: jq is not on PATH\n' >&2
  exit 5
}
forge=github cli=gh
if command -v odev >/dev/null && [[ $(odev project which --json 2>/dev/null | jq -r '.kind // empty') == onedev ]]; then
  forge=onedev cli=odev
fi
command -v "$cli" >/dev/null || {
  printf 'merge-on-green: %s is not on PATH\n' "$cli" >&2
  exit 5
}
bound=${MERGE_ON_GREEN_TIMEOUT:-1800}
poll=${MERGE_ON_GREEN_POLL:-5}

refuse() {
  printf 'merge-on-green: refused: %s\n' "$1" >&2
  exit 6
}
[[ $(git rev-parse HEAD 2>/dev/null) == "$sha" ]] || refuse "$sha is not the local HEAD"
[[ -z $(git status --porcelain 2>/dev/null) ]] || refuse 'the working tree is not clean'
if [[ $forge == github ]]; then
  [[ $(gh pr view "$pr" --json headRefOid --jq .headRefOid) == "$sha" ]] || refuse "$sha is not the head of #$pr on the forge"
fi

send_parent() {
  local to rt
  rt=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/report-to
  [[ -x $rt ]] || rt=$rt.sh
  to=$("$rt") || to=
  [[ -n $to ]] && hc send "$to" "$1"
}

gh_failed() {
  local billing=0 name link job steps secs names failed_rows
  failed_rows=$(gh pr checks "$pr" --json name,bucket,link --jq '.[] | select(.bucket == "fail") | [.name, .link] | @tsv' 2>/dev/null) || failed_rows=""
  while IFS=$'\t' read -r name link; do
    [[ -n $name ]] || continue
    [[ $link =~ ^https://github\.com/([^/]+/[^/]+)/actions/runs/[0-9]+/job/([0-9]+) ]] || continue
    job=$(gh api "repos/${BASH_REMATCH[1]}/actions/jobs/${BASH_REMATCH[2]}" \
      --jq '[(.steps | length), (((.completed_at | sub("\\.[0-9]+Z$"; "Z")) | fromdate) - ((.started_at | sub("\\.[0-9]+Z$"; "Z")) | fromdate))] | @tsv' 2>/dev/null) || continue
    read -r steps secs <<<"$job"
    if ((steps == 0 && secs <= 3)); then
      printf 'merge-on-green: #%s job "%s" failed in %ss with no steps run: GitHub refused it, probably for billing. Check the Actions minutes; it is not a test failure.\n' "$pr" "$name" "$secs" >&2
      billing=1
    fi
  done <<<"$failed_rows"
  ((billing == 0)) || exit 3
  names=$(gh pr checks "$pr" --json name,bucket --jq '.[] | select(.bucket == "fail") | .name' 2>/dev/null) || names=
  if [[ -n $names ]]; then
    while IFS= read -r name; do printf 'merge-on-green: failed check: %s\n' "$name" >&2; done <<<"$names"
    printf 'merge-on-green: #%s has a failed check; read its log\n' "$pr" >&2
  else
    printf 'merge-on-green: #%s: no check has reported a failure\n' "$pr" >&2
  fi
  exit 1
}

rc=0 totals='' direct_merge=0
if [[ $forge == onedev ]]; then
  errf=$tmp_dir/odev.err
  totals=$(odev pr checks "$pr" --head "$sha" --wait --timeout "${bound}s" 2>"$errf") || rc=$?
  err=$(<"$errf")
  case $rc in
    0) ;;
    1)
      [[ -n $totals ]] || refuse "odev: ${err:-no answer}"
      printf 'merge-on-green: #%s has a failed check: %s\n' "$pr" "$totals" >&2
      exit 1
      ;;
    *)
      printf 'merge-on-green: #%s checks did not finish in time: %s\n' "$pr" "$totals" >&2
      exit 4
      ;;
  esac
else
  if ((merge)); then
    merge_err=$tmp_dir/merge.err
    if ! gh pr merge "$pr" --auto --merge --match-head-commit "$sha" --delete-branch 2>"$merge_err"; then
      if grep -qiE 'clean status|already mergeable|not enabled' "$merge_err"; then
        direct_merge=1
      else
        cat "$merge_err" >&2
        printf 'merge-on-green: could not queue the merge of #%s\n' "$pr" >&2
        exit 5
      fi
    fi
  fi
  timeout "$bound" gh pr checks "$pr" --watch --fail-fast || rc=$?
  case $rc in
    0)
      [[ $(gh pr view "$pr" --json headRefOid --jq .headRefOid) == "$sha" ]] || refuse "the head of #$pr moved during the wait"
      totals=$(gh pr checks "$pr" --json bucket --jq '[.[].bucket] | group_by(.) | map("\(length) \(.[0])") | join(", ")') || totals=unknown
      ;;
    124)
      printf 'merge-on-green: #%s checks did not finish in time\n' "$pr" >&2
      exit 4
      ;;
    *) gh_failed ;;
  esac
fi

if ((merge == 0)); then
  # shellcheck disable=SC2310 # the || branch reports the failure
  send_parent "$(<"$msg")
Checked by merge-on-green at head $sha: checks $totals." || {
    printf 'merge-on-green: #%s checks passed, but the message to the parent was not sent\n' "$pr" >&2
    exit 5
  }
  printf 'merge-on-green: #%s checks passed; the code-ready message is sent\n' "$pr"
  exit 0
fi

if [[ $forge == onedev ]]; then
  odev pr merge "$pr" --head "$sha" --delete-branch || {
    printf 'merge-on-green: could not merge #%s\n' "$pr" >&2
    exit 5
  }
else
  if ((direct_merge)); then
    gh pr merge "$pr" --merge --match-head-commit "$sha" --delete-branch || {
      printf 'merge-on-green: could not merge #%s\n' "$pr" >&2
      exit 5
    }
  fi
  state='' merge_state='' waited=0
  while :; do
    info=$(gh pr view "$pr" --json state,mergeStateStatus --jq '[.state, (.mergeStateStatus // "")] | @tsv' 2>/dev/null) || info=""
    IFS=$'\t' read -r state merge_state <<<"$info"
    [[ $state == MERGED ]] && break
    if [[ $state == CLOSED || $merge_state == DIRTY || $merge_state == CONFLICTING ]]; then
      printf 'merge-on-green: #%s cannot merge (state=%s, mergeState=%s)\n' "$pr" "${state:-unknown}" "${merge_state:-unknown}" >&2
      exit 5
    fi
    ((waited < bound)) || {
      printf 'merge-on-green: #%s checks passed but it is not merged after %ss\n' "$pr" "$bound" >&2
      exit 4
    }
    sleep "$poll"
    waited=$((waited + poll))
  done
fi
# shellcheck disable=SC2310 # the || branch reports the failure
send_parent "PASS merge-ready: #$pr merged at head $sha (checks $totals). The worktree and local branch are yours to remove." || {
  printf 'merge-on-green: #%s is merged, but the message to the parent was not sent\n' "$pr" >&2
  exit 5
}
printf 'merge-on-green: #%s is merged; the merge-ready message is sent\n' "$pr"
