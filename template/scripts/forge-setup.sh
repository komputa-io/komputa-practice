#!/usr/bin/env bash
# Sets up the forge vocabulary (scripts/forge/vocab.tsv) for this project.
#   scripts/forge-setup.sh --forge github|onedev [--apply]
# Dry run by default: it prints what is missing and changes nothing.
#   github: needs gh, signed in. Each label in the vocabulary that the repo lacks is
#           created with --apply.
#   onedev: needs odev and jq, with host and project set (odev config view). The Triage,
#           Priority, Type and State values are server settings: this script only checks
#           them and prints what is missing, and --apply changes nothing. An administrator
#           adds the values in Administration > Issue Settings. Without an administrator's
#           token odev reads the values in use, so a value no issue has yet shows as missing.
# Exit 0 when nothing is missing at the end, 1 when something is, 2 on misuse.
set -Eeuo pipefail
shopt -s inherit_errexit
trap 'printf "%s: line %d: %s exited %d\n" "${0##*/}" "$LINENO" "$BASH_COMMAND" "$?" >&2' ERR
usage() {
  printf 'usage: scripts/forge-setup.sh --forge github|onedev [--apply]\n' >&2
  exit 2
}

forge='' apply=0
while (($# > 0)); do
  case "$1" in
    --apply) apply=1 ;;
    --forge)
      (($# > 1)) || usage
      forge=$2
      shift
      ;;
    *) usage ;;
  esac
  shift
done
[[ "$forge" =~ ^(github|onedev)$ ]] || usage
vocab_file="$(dirname "${BASH_SOURCE[0]}")/forge/vocab.tsv"
missing=0

if [[ "$forge" == github ]]; then
  existing=$(gh api --paginate "repos/{owner}/{repo}/labels?per_page=100" --jq '.[].name')
  while IFS=$'\t' read -r group word _ label; do
    [[ "$group" != '#'* && "$label" != '-' && -n "$word" ]] || continue
    if grep -Fxq -- "$label" <<<"$existing"; then
      printf 'ok       label %s\n' "$label"
    elif ((apply)); then
      color=ededed
      [[ "$label" != security ]] || color=b60205
      gh api -X POST "repos/{owner}/{repo}/labels" -f "name=$label" -f "color=$color" >/dev/null
      printf 'created  label %s\n' "$label"
    else
      printf 'missing  label %s (would create it)\n' "$label"
      missing=$((missing + 1))
    fi
  done <"$vocab_file"
else
  fields=$(odev issue fields --json)
  states=$(odev issue states --json)
  [[ "$(jq -r .source <<<"$fields")" != observed ]] || printf 'note: odev read the values in use, not the server settings\n'
  while IFS=$'\t' read -r group _ cell _; do
    [[ "$group" != '#'* && "$cell" == *=* ]] || continue
    field=${cell%%=*} value=${cell#*=}
    if [[ "$field" == State ]]; then
      found=$(jq -r --arg v "$value" '[.states[].name] | index($v) != null' <<<"$states")
    else
      found=$(jq -r --arg f "$field" --arg v "$value" '[.fields[] | select(.name == $f) | .choices[]] | index($v) != null' <<<"$fields")
    fi
    if [[ "$found" == true ]]; then
      printf 'ok       %s = %s\n' "$field" "$value"
    else
      printf 'missing  %s = %s (add it to the server'"'"'s issue settings; this script never edits the server)\n' "$field" "$value"
      missing=$((missing + 1))
    fi
  done <"$vocab_file"
fi
((apply)) || [[ "$forge" != github ]] || printf '(dry run: add --apply to create the missing labels)\n'
((missing == 0)) || exit 1
