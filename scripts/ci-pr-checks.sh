#!/usr/bin/env bash
# The PR-only checks of the OneDev `check` job: the scrub check over each commit the PR adds, and the branch-name judge on
# the PR's source branch. scripts/check.sh runs after it, in the same job.
#   scripts/ci-pr-checks.sh PR_NUMBER
# Environment: ODEV_HOST, ODEV_PROJECT and ODEV_TOKEN (to read the PR's source branch), SCRUB_DENYLIST (the path of the
# private denylist, one item per line). The job fails when the file is missing or empty, so an unset secret cannot pass.
# Exit 0: both clean. 1: a check failed. 2: wrong arguments or setup.
set -Eeuo pipefail
shopt -s inherit_errexit
trap 'printf "%s: line %d: %s exited %d\n" "${0##*/}" "$LINENO" "$BASH_COMMAND" "$?" >&2' ERR
die() {
  printf 'ci-pr-checks: %s\n' "$*" >&2
  exit 2
}

(($# == 1)) && [[ $1 =~ ^[1-9][0-9]*$ ]] || die 'usage: scripts/ci-pr-checks.sh PR_NUMBER'
pr=$1
: "${ODEV_HOST:?set ODEV_HOST}" "${ODEV_PROJECT:?set ODEV_PROJECT}" "${ODEV_TOKEN:?set ODEV_TOKEN}"
cd -- "$(git rev-parse --show-toplevel)"
base=${CI_BASE_REF:-origin/main}

# The denylist is private and stays out of this repo. An empty one would pass every commit, so it fails the job.
entries=0
if [[ -f ${SCRUB_DENYLIST-} ]]; then
  # The same normalisation as scrub-check.sh: CRLF, edge blanks, comments and empty lines go.
  entries=$(sed -e 's/\r$//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^#/d' -e '/^$/d' -- "$SCRUB_DENYLIST" | wc -l)
fi
((entries > 0)) || {
  printf 'ci-pr-checks: the SCRUB_DENYLIST file is missing or holds no entry (only blanks and comments); is the SCRUB_DENYLIST job secret set?\n' >&2
  exit 1
}

# The build checks out the PR's merge preview, so base..HEAD holds the merge commit and every commit the PR adds.
scripts/scrub-check.sh --range "$base..HEAD"

# A branch made outside an agent (the forge's web page, another clone) is judged by the same hook as an agent's.
head_ref=$(curl -fsS --max-time 30 -H @<(printf 'Authorization: Bearer %s\n' "$ODEV_TOKEN") -G \
  --data-urlencode "query=\"Target Project\" is \"$ODEV_PROJECT\" and \"Number\" is \"$pr\"" \
  --data-urlencode 'offset=0' --data-urlencode 'count=1' "${ODEV_HOST%/}/~api/pulls" | jq -er '.[0].sourceBranch') \
  || die "could not read the source branch of pull request $pr"
printf 'ci-pr-checks: source branch %s\n' "$head_ref"
jq -nc --arg c "git switch -c $head_ref" '{tool_name:"Bash",tool_input:{command:$c}}' | gates/block-branch-name.sh || exit 1
