#!/bin/bash
# Refuse a Read, Grep, or Bash command that reads a credential file, so secrets
# never enter the model context. Example/template files pass.
#
# Fail-closed per gates/CONTRACT.md: malformed JSON or wrong-typed fields refuse (exit 2).
# Safe inspection of `.env` (counts or key names only) is allowed ONLY as a single-stage
# command (never after an arbitrary pipeline stage such as `tee` that could leak values).
set -uo pipefail
# shellcheck disable=SC2329 # run by the EXIT trap
on_exit() {
  local rc=$?
  if ((rc != 0 && rc != 2)); then
    echo "BLOCKED [credential read: internal error]: the guard failed (exit $rc), so the call is refused." >&2
    exit 2
  fi
}
trap on_exit EXIT

command -v jq >/dev/null || {
  echo "BLOCKED [credential read]: jq is not installed, so the call is refused." >&2
  exit 2
}

INPUT=$(cat)
jq -e -s 'length == 1 and (.[0] | type == "object")' >/dev/null 2>&1 <<<"$INPUT" || {
  echo "BLOCKED [credential read: malformed payload]: input is not one JSON object." >&2
  exit 2
}

TOOL=$(jq -r '.tool_name // "" | if type == "string" then . else error("bad tool_name") end' <<<"$INPUT" 2>/dev/null) || {
  echo "BLOCKED [credential read: malformed payload]: tool_name is not a string." >&2
  exit 2
}
TARGET=$(jq -r '
  if .tool_name == "Bash" then (.tool_input.command | if type == "string" then . else error("bad command") end)
  elif .tool_name == "Grep" then ((.tool_input.path // "") | if type == "string" then . else error("bad path") end)
  else ((.tool_input.file_path // "") | if type == "string" then . else error("bad file_path") end)
  end
' <<<"$INPUT" 2>/dev/null) || {
  echo "BLOCKED [credential read: malformed payload]: missing or wrong-typed tool_input field." >&2
  exit 2
}

CREDENTIAL_FILE='(^|/)(\.env(\.[A-Za-z0-9_-]+)?|id_(rsa|dsa|ecdsa|ed25519)(_sk)?|[^/]*\.(pem|key|p12|pfx)|\.netrc|\.npmrc|\.pypirc|\.pgpass|\.credentials\.json|\.git-credentials|credentials|service[-_]?account[^/]*\.json|\.aws/credentials|\.kube/config|\.docker/config\.json)$'
TEMPLATE='\.(example|sample|template|pub)$'
READERS='(^|[;&|(`"'"'"'<]|\s)([^[:space:];&|]*/)?(cat|tac|nl|od|dd|less|more|head|tail|bat|grep|rg|awk|sed|source|xxd|strings|base64|cut|sort|diff|jq|perl|python3?|node|ruby|\.)([[:space:]<]|$)'
DOTENV='(^|/)\.env(\.[A-Za-z0-9_-]+)?$'

Q='["'"'"']?'
SAFE_SINGLE_STAGE=(
  "^[[:space:]]*wc([[:space:]]|$)"
  "^[[:space:]]*grep[[:space:]]+-[A-Za-z]*[clLq][A-Za-z]*[[:space:]]+[^-]"
  "^[[:space:]]*grep[[:space:]]+-[A-Za-z]*o[A-Za-z]*[[:space:]]+${Q}\^\[[A-Za-z0-9_-]+\](\[[A-Za-z0-9_-]+\])?[*+]?${Q}([[:space:]]|$)"
  "^[[:space:]]*cut[[:space:]]+(-d[[:space:]]*${Q}=${Q}[[:space:]]+-f[[:space:]]*1|-f[[:space:]]*1[[:space:]]+-d[[:space:]]*${Q}=${Q})([[:space:]]|$)"
  "^[[:space:]]*sed[[:space:]]+(-E[[:space:]]+)?${Q}s/=\.\*//g?${Q}([[:space:]]|$)"
  "^[[:space:]]*awk[[:space:]]+-F[[:space:]]*${Q}=${Q}[[:space:]]+${Q}\{\s*print \\\$1;?\s*\}${Q}([[:space:]]|$)"
)

names_credential() { # names_credential <text>: print first credential path it names
  local word cleaned
  set -f
  for word in $1; do
    cleaned=${word//[\"\'\`<>\$\(\)]/}
    cleaned=${cleaned#if=}
    if [[ $cleaned =~ $CREDENTIAL_FILE ]] && ! [[ $cleaned =~ $TEMPLATE ]]; then
      printf '%s\n' "$cleaned"
      return 0
    fi
  done
  return 1
}

is_safe_single() { # is_safe_single <cmd> <file>
  local stage=$1 file=$2 re
  # Reject -e flag tricks like `grep -e -c -e . .env`
  [[ $stage == *" -e "* || $stage == *" --regexp"* ]] && return 1
  if ! [[ $file =~ $DOTENV ]]; then
    [[ $stage =~ ${SAFE_SINGLE_STAGE[0]} || $stage =~ ${SAFE_SINGLE_STAGE[1]} ]] && return 0
    return 1
  fi
  for re in "${SAFE_SINGLE_STAGE[@]}"; do
    [[ $stage =~ $re ]] && return 0
  done
  return 1
}

block() {
  echo "BLOCKED: '$1' is a credential file. Do not read credential files. Read one secret with: ${HOOK_SECRET_TOOL:-<secret-tool>} <service> [field]. Safe single-stage counts/key names pass: grep -c, grep -o '^[A-Z_]*', cut -d= -f1." >&2
  exit 2
}

ONEDEV_SETTING='projects/[^/[:space:]"'"'"']+/(setting|%73etting)([^A-Za-z0-9_]|$)'
if [[ "$TOOL" == "Bash" ]] && [[ "$TARGET" =~ (^|[^A-Za-z0-9_])(curl|wget|odev|http|xh|python3?)([[:space:]]|$) ]] && [[ "$TARGET" =~ $ONEDEV_SETTING ]]; then
  echo "BLOCKED: OneDev's projects/<id>/setting document holds every job secret in clear, so a call to it prints them. Use a narrower endpoint (odev branch, odev secret list prints names only)." >&2
  exit 2
fi

if [[ "$TOOL" != "Bash" ]]; then
  if hit=$(names_credential "$TARGET"); then
    block "$hit"
  fi
  exit 0
fi

# Strip output redirection targets (> .env, >> .env) so creating/appending stays allowed,
# while preserving input redirection (< .env, $(<.env)).
CMD=$(sed -E 's/>>?[[:space:]]*[^[:space:];&|]+//g' <<<"$TARGET")

# Catch bash input redirection / $(<.env) directly even without an explicit reader binary.
SUB_REDIR='\$\(<[^)]+\)'
IN_REDIR='(^|[^<])<[[:space:]]*[^<&[:space:]]'
if [[ $CMD =~ $SUB_REDIR ]] || [[ $CMD =~ $IN_REDIR ]] || [[ $CMD =~ $READERS ]]; then
  while IFS= read -r pipeline; do
    file=$(names_credential "$pipeline") || continue
    [[ $pipeline =~ $SUB_REDIR || $pipeline =~ $IN_REDIR || $pipeline =~ $READERS ]] || continue
    IFS='|' read -ra stages <<<"$pipeline"
    if ((${#stages[@]} == 1)); then
      is_safe_single "${stages[0]}" "$file" || block "$file"
    else
      # Multi-stage pipelines: only allow safe 2-stage `cat .env | wc/cut/sed/awk/grep-safe`
      # where stage 1 is strictly a pure reader with no side-effecting tee/redirection.
      if ((${#stages[@]} == 2)) && [[ ${stages[0]} =~ ^[[:space:]]*cat[[:space:]] ]] \
        && [[ ${stages[0]} != *">>"* && ${stages[0]} != *">"* && ${stages[0]} != *tee* ]] \
        && is_safe_single "${stages[1]}" "$file"; then
        continue
      fi
      block "$file"
    fi
  done < <(sed -E 's/(&&|\|\||;)/\n/g' <<<"$CMD")
fi

exit 0
