#!/usr/bin/env bash
# Prints the arguments for a role line of the model sheet, so a template's command can start the worker on the model
# the sheet names: claude $(role-args.sh feature), or pi $(role-args.sh --harness pi feature)
#   role-args.sh [--harness claude|pi] <role line name>...   e.g. feature, bug-fix, "judgment and prose", verifier; the
#   first name with a line wins. The harness defaults to $KOMPUTA_HARNESS, else claude.
# A terminal started with `--label model=<value>` (a move-up) uses that value, not the sheet; `--label role=<name>` tries
# that line first.
# Rules match app/server/src/fleet/analysis/runner.ts (modelOf), plus `default effort:`.
# The sheet is $PSTACK_MODELS, else ~/.claude/pstack-models.md. A repo sheet, .claude/models.md at the top of the git
# checkout, goes first: its line for a role wins over the sheet's.
# The value `local` runs the role on the local model in $LOCAL_MODEL_SETTINGS, else ~/.config/herdr-core/local-model.json:
# a Claude settings file whose `model` it prints with `--settings <file>`. It does so only when the file's env entry
# LOCAL_MODEL_HEALTH_URL answers `"loaded":true` and no other live terminal has the label backend=local; then a template worker labels
# its own terminal backend=local. Else it says why on stderr and uses the sheet's line for the role.
# Output for claude: `--model <m>` and, when there is an effort, `--effort <e>`.
# Output for pi: `--model <id>` and `--thinking <e>`. The role lines come from the same sheet; a model alias becomes a
# Pi model ID through the first `pi models: <alias>=<id>, ...` line that maps it, in the repo sheet, then Pi's own
# sheet ($PI_CODING_AGENT_DIR, else ~/.pi/agent, /pstack-models.md, which the pstack Pi extension reads), then the
# sheet; an alias with no mapping passes as it is, for Pi to resolve. The value `local` runs on claude only.
# With no sheet, no such line or an unreadable value it prints nothing, says so on stderr, and the agent runs on its
# own default.
# Exit 0: always, so a template still starts. 2: wrong arguments.
set -Eeuo pipefail
shopt -s inherit_errexit

harness=${KOMPUTA_HARNESS:-claude}
if [[ ${1-} == --harness ]]; then
  harness=${2-}
  shift 2 || set --
fi
if (($# < 1)) || [[ $harness != claude && $harness != pi ]]; then
  printf 'usage: role-args.sh [--harness claude|pi] <role line name>...\n' >&2
  exit 2
fi
sheet=${PSTACK_MODELS:-$HOME/.claude/pstack-models.md}
pi_sheet=${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}/pstack-models.md
top=$(git rev-parse --show-toplevel 2>/dev/null || true)
repo_sheet=${top:+$top/.claude/models.md}

trim() { printf '%s' "$1" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'; }

# The Pi model ID for an alias: the first `pi models:` line that maps it, else the alias itself.
pi_model() {
  local alias=$1 f line pair a
  local -a pairs
  for f in "$repo_sheet" "$pi_sheet" "$sheet"; do
    [[ -n $f && -r $f ]] || continue
    while IFS= read -r line || [[ -n $line ]]; do
      line=$(trim "$line")
      [[ $line == 'pi models:'* ]] || continue
      IFS=, read -ra pairs <<<"${line#pi models:}"
      for pair in "${pairs[@]}"; do
        [[ $pair == *=* ]] || continue
        a=$(trim "${pair%%=*}")
        [[ $a == "$alias" ]] || continue
        pair=$(trim "${pair#*=}")
        [[ -n $pair ]] || continue
        printf '%s' "$pair"
        return 0
      done
    done <"$f"
  done
  printf '%s' "$alias"
}

# `<model> [@<effort>]`: print the arguments, or fail when the value is not one. A Pi model may be a full ID.
args_of() {
  local value=$1 default=$2 re='^([a-z][a-z0-9.-]*)([[:space:]]+@(low|medium|high|xhigh|max))?$'
  [[ $harness == pi ]] && re='^([A-Za-z0-9~][A-Za-z0-9._/~-]*)([[:space:]]+@(low|medium|high|xhigh|max))?$'
  [[ $value =~ $re ]] || return 1
  local model=${BASH_REMATCH[1]} effort=${BASH_REMATCH[3]:-}
  [[ $model == inherit-parent || $model == auto ]] && return 1
  [[ -n $effort || ! $default =~ ^(low|medium|high|xhigh|max)$ ]] || effort=$default
  if [[ $harness == pi ]]; then
    printf -- '--model %s' "$(pi_model "$model")"
    [[ -z $effort ]] || printf -- ' --thinking %s' "$effort"
  else
    printf -- '--model %s' "$model"
    [[ -z $effort ]] || printf -- ' --effort %s' "$effort"
  fi
  printf '\n'
}

# The value of `role`'s line in `sheet_file`, trimmed; fails when the file is unreadable or has no such line.
line_of() {
  local sheet_file=$1 role=$2 line p
  local -a parts
  [[ -n $sheet_file && -r $sheet_file ]] || return 1
  while IFS= read -r line || [[ -n $line ]]; do
    [[ $line == *:* ]] || continue
    IFS=, read -ra parts <<<"${line%%:*}"
    for p in "${parts[@]}"; do
      p=$(printf '%s' "$p" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
      [[ $p == "$role" ]] || continue
      printf '%s\n' "${line#*:}" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'
      return 0
    done
  done <"$sheet_file"
  return 1
}

# The arguments for the local model when it is up and free; else a reason on stderr and a failure.
local_args() {
  local cfg=${LOCAL_MODEL_SETTINGS:-$HOME/.config/herdr-core/local-model.json} model health others
  if [[ $harness == pi ]]; then
    printf 'role-args: local model not used: it runs on claude only; using the sheet\n' >&2
    return 1
  fi
  if ! command -v jq >/dev/null || ! command -v curl >/dev/null; then
    printf 'role-args: local model not used: jq or curl is not on PATH; using the sheet\n' >&2
    return 1
  fi
  [[ -r $cfg ]] || {
    printf 'role-args: local model not used: no settings file at %s; using the sheet\n' "$cfg" >&2
    return 1
  }
  model=$(jq -r '.model // empty' "$cfg" 2>/dev/null) || model=
  health=$(jq -r 'getpath(["env", "LOCAL_MODEL_HEALTH_URL"]) // empty' "$cfg" 2>/dev/null) || health=
  [[ -n $model && -n $health ]] || {
    printf 'role-args: local model not used: %s needs "model" and the env entry LOCAL_MODEL_HEALTH_URL; using the sheet\n' "$cfg" >&2
    return 1
  }
  curl -fsS --max-time 2 "$health" 2>/dev/null | jq -e '.loaded == true' >/dev/null 2>&1 || {
    printf 'role-args: local model not used: %s is down or not loaded; using the sheet\n' "$health" >&2
    return 1
  }
  if [[ -n ${HC_TERMINAL_ID:-} ]] && command -v hc >/dev/null; then
    # shortcut: two workers that start in the same second can both pass; the second then queues at the server
    others=$(hc ls --json --label backend=local 2>/dev/null \
      | jq --arg me "$HC_TERMINAL_ID" '[.terminals[] | select(.address != $me)] | length' 2>/dev/null) || others=0
    ((${others:-0} == 0)) || {
      printf 'role-args: local model not used: another live terminal has backend=local; using the sheet\n' >&2
      return 1
    }
    # Only a worker holds the lock: a lead or a check run by hand would hold it for as long as its pane lives.
    [[ -z ${template:-} ]] || hc label "$HC_TERMINAL_ID" backend=local >/dev/null 2>&1 || true
  fi
  printf -- '--model %s --settings %s\n' "$model" "$cfg"
}

# Labels on this terminal, set by `hc run --label`: `model=<value>` is a move-up and wins over the sheet; `role=<name>`
# names a line to try before the template's own (`role=verifier` on the reviewer template).
if [[ -n ${HC_TERMINAL_ID:-} ]] && ! command -v jq >/dev/null; then
  printf 'role-args: jq is not on PATH, so the labels model= and role= cannot be read; using the sheet\n' >&2
elif [[ -n ${HC_TERMINAL_ID:-} ]] && command -v hc >/dev/null; then
  labels=$(hc get "$HC_TERMINAL_ID" 2>/dev/null | jq -r '"\(.labels.model // "")|\(.labels.role // "")|\(.template // "")"' 2>/dev/null || true)
  IFS='|' read -r label_model label_role template <<<"$labels"
  if [[ ${label_model:-} == local ]]; then
    # shellcheck disable=SC2310 # local_args only prints; a failure is the answer, not an error
    local_args && exit 0
  elif [[ -n ${label_model:-} ]]; then
    # shellcheck disable=SC2310 # args_of only prints; a failure is the answer, not an error
    args_of "$label_model" "" && exit 0
    printf 'role-args: label model=%s is not "<model> [@<effort>]"; using the sheet\n' "$label_model" >&2
  fi
  [[ -z ${label_role:-} ]] || set -- "$label_role" "$@"
fi

[[ -r $sheet ]] || {
  printf 'role-args: no model sheet at %s; %s runs on its default model\n' "$sheet" "$harness" >&2
  exit 0
}

default=$(sed -n 's/^default effort:[[:space:]]*//p' "$sheet" | head -n 1 | sed 's/[[:space:]]*$//')
for role in "$@"; do
  # shellcheck disable=SC2310 # line_of fails when a sheet has no line; then the next sheet is tried
  value=$(line_of "$repo_sheet" "$role") || value=$(line_of "$sheet" "$role") || continue
  if [[ $value == local ]]; then
    # shellcheck disable=SC2310
    local_args && exit 0
    # shellcheck disable=SC2310
    value=$(line_of "$sheet" "$role") || value=
    [[ -n $value && $value != local ]] || {
      printf 'role-args: the sheet has no other line for "%s" to fall back to; %s runs on its default model\n' "$role" "$harness" >&2
      exit 0
    }
  fi
  # shellcheck disable=SC2310
  args_of "$value" "$default" && exit 0
  printf 'role-args: "%s: %s" is not "<model> [@<effort>]"; %s runs on its default model\n' "$role" "$value" "$harness" >&2
  exit 0
done

printf 'role-args: %s has no "%s" line; %s runs on its default model\n' "$sheet" "$*" "$harness" >&2
exit 0
