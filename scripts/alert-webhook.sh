#!/usr/bin/env bash
# Pluggable alert webhook for practice-watch (WATCH_ALERT_CMD) or manual operator alerts.
# Sends one redacted message to Mattermost, Slack, ntfy, or a generic JSON webhook.
#   ALERT_WEBHOOK_URL=https://... scripts/alert-webhook.sh [--apply] <message>
# Env:
#   ALERT_WEBHOOK_URL     target URL (required with --apply)
#   ALERT_WEBHOOK_FORMAT  mattermost | slack | ntfy | json (default: slack — works for Mattermost & Slack)
#   ALERT_WEBHOOK_APPLY   set to 1 to send when invoked as WATCH_ALERT_CMD (which passes only $1)
#   ALERT_SESSION_ID      optional session id; appends the redacted last reply from scripts/last-reply.mjs
# Exit 0: sent or dry-run printed. 1: error. 2: misuse.
set -Eeuo pipefail
shopt -s inherit_errexit
trap 'printf "%s: line %d: %s exited %d\n" "${0##*/}" "$LINENO" "$BASH_COMMAND" "$?" >&2' ERR

die() {
  printf 'alert-webhook: %s\n' "$*" >&2
  exit 1
}
usage() {
  printf 'usage: ALERT_WEBHOOK_URL=<url> scripts/alert-webhook.sh [--apply] <message>\n' >&2
  exit 2
}

apply=${ALERT_WEBHOOK_APPLY:-0}
if [[ ${1-} == --apply ]]; then
  apply=1
  shift
fi
(($# == 1)) && [[ -n $1 ]] || usage
msg=$1

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
if [[ -n ${ALERT_SESSION_ID:-} ]] && command -v node >/dev/null 2>&1 && [[ -f $here/last-reply.mjs ]]; then
  reply=$(node "$here/last-reply.mjs" "$ALERT_SESSION_ID" --max-chars 1200 2>/dev/null || true)
  if [[ -n $reply ]]; then
    msg+=$'\n\n'"$reply"
  fi
fi

fmt=${ALERT_WEBHOOK_FORMAT:-slack}
case $fmt in
  slack | mattermost | json | ntfy) ;;
  *) die "unknown ALERT_WEBHOOK_FORMAT: $fmt (use slack, mattermost, ntfy, or json)" ;;
esac

if [[ $apply != 1 ]]; then
  printf 'alert-webhook (dry run, format=%s): %s\n' "$fmt" "$msg"
  printf 'To send: ALERT_WEBHOOK_URL=<url> %s --apply <message>\n' "$0"
  exit 0
fi

[[ -n ${ALERT_WEBHOOK_URL:-} ]] || die "ALERT_WEBHOOK_URL is not set"
command -v curl >/dev/null 2>&1 || die "curl is required"

if [[ $fmt == ntfy ]]; then
  curl -fsS --max-time 15 --retry 2 -X POST \
    -H 'Title: Komputa Practice Alert' \
    --data-binary "$msg" \
    "$ALERT_WEBHOOK_URL" >/dev/null
else
  command -v jq >/dev/null 2>&1 || die "jq is required for JSON webhook formats"
  payload=$(jq -nc --arg text "$msg" '{text: $text}')
  curl -fsS --max-time 15 --retry 2 -X POST \
    -H 'Content-Type: application/json' \
    --data-binary "$payload" \
    "$ALERT_WEBHOOK_URL" >/dev/null
fi
printf 'alert-webhook: sent (%s)\n' "$fmt"
