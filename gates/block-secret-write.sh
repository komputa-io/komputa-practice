#!/bin/bash
# Refuse a write that puts a credential into a file.
# Enforces the working rule: never put a secret in a file.
#
# Fail-closed per gates/CONTRACT.md: malformed JSON, non-object payloads, and
# wrong-typed tool_input fields are refused (exit 2).
set -uo pipefail
# shellcheck disable=SC2329 # run by the EXIT trap
on_exit() {
  local rc=$?
  if ((rc != 0 && rc != 2)); then
    echo "BLOCKED [secret write: internal error]: the guard failed (exit $rc), so the write is refused." >&2
    exit 2
  fi
}
trap on_exit EXIT

SECRET_PATTERNS=(
  "-----BEGIN [A-Z ]*PRIVATE KEY-----"
  "(AKIA|ASIA)[0-9A-Z]{16}"
  "gh[pousr]_[A-Za-z0-9]{36}"
  "github_pat_[A-Za-z0-9_]{22,}"
  "glpat-[A-Za-z0-9_-]{20}"
  "sk-ant-[A-Za-z0-9_-]{20,}"
  "sk-(proj|svcacct)-[A-Za-z0-9_-]{20,}"
  "sk-[A-Za-z0-9]{32,}"
  "[srp]k_live_[A-Za-z0-9]{16,}"
  "AIza[A-Za-z0-9_-]{35}"
  "npm_[A-Za-z0-9]{30,}"
  "pypi-[A-Za-z0-9_-]{30,}"
  "AGE-SECRET-KEY-1[A-Z0-9]{40,}"
  "xox[baprs]-[A-Za-z0-9-]{10,}"
)

if ! command -v jq >/dev/null; then
  echo "BLOCKED: jq is not installed, so the secret check cannot read this write. Install jq." >&2
  exit 2
fi

# Prints the first pattern that an added text matches, or nothing. Fails on non-object or wrong-typed fields.
# shellcheck disable=SC2016 # $ti, $t and $ARGS are jq variables
if ! hit=$(jq -s -r '
  def must_str(k):
    if has(k) and (.[k] != null) then
      (if (.[k] | type) == "string" then .[k] else error("wrong type for " + k) end)
    else empty end;
  if length == 1 and (.[0] | type == "object") then .[0] else error("not one JSON object") end
  | . as $p
  | (if has("tool_name") and (.tool_name != null) and ((.tool_name | type) != "string") then error("wrong tool_name") else . end)
  | $p.tool_input as $ti
  | [ if $p.tool_name == "apply_patch" then
        (if ($ti | type) == "object" then ($ti | must_str("command"), must_str("input"))
         elif ($ti | type) == "string" then $ti
         elif $ti == null then empty
         else error("wrong tool_input type") end)
        | split("\n")[] | select(startswith("+")) | .[1:]
      else
        if $ti == null then empty
        elif ($ti | type) != "object" then error("tool_input not object")
        else
          ($ti | must_str("content"), must_str("new_string")),
          (if ($ti | has("edits")) and ($ti.edits != null) then
             if ($ti.edits | type) == "array" then
               $ti.edits[] | if type == "object" then must_str("new_string") else error("edit not object") end
             else error("edits not array") end
           else empty end)
        end
      end ] as $t
  | first($ARGS.positional[] as $re | select(any($t[]; test($re))) | $re) // empty
' --args -- "${SECRET_PATTERNS[@]}" 2>/dev/null); then
  echo "BLOCKED: the hook payload is malformed or has wrong-typed fields, so the secret check cannot read this write." >&2
  exit 2
fi

if [[ -n "$hit" ]]; then
  echo "BLOCKED: the content matches secret pattern '$hit'. Do not write secrets to files. Read a secret at run time with: ${HOOK_SECRET_TOOL:-<secret-tool>} <service> [field]" >&2
  exit 2
fi

exit 0
