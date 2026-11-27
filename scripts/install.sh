#!/usr/bin/env bash
# Install the practice for one agent: link the skills, import the working rules, and load the guards.
# A dry run by default: it prints each change and changes nothing. Add --apply to make them.
#   scripts/install.sh --agent pi|claude [--apply] [--nudge]
#   scripts/install.sh --agent pi|claude --uninstall [--apply]   (undo it; also a dry run by default)
# Safe to run again: each step checks first and skips what is already done.
# shellcheck disable=SC2016 # bash -c and jq programs are single-quoted on purpose
set -Eeuo pipefail
shopt -s inherit_errexit
trap 'echo "install: failed at line $LINENO" >&2' ERR

die() {
  echo "install: $*" >&2
  exit 1
}

agent='' apply=0 nudge=0 uninstall=0
while (($#)); do
  case $1 in
    --agent)
      (($# >= 2)) || die "--agent needs pi or claude"
      agent=$2
      shift
      ;;
    --apply) apply=1 ;;
    --nudge) nudge=1 ;;
    --uninstall) uninstall=1 ;;
    -h | --help)
      sed -n 2,6p "$0"
      exit 0
      ;;
    *) die "unknown option $1 (use --agent pi|claude, --apply, --nudge, --uninstall)" ;;
  esac
  shift
done
[[ $agent == pi || $agent == claude ]] || die "give --agent pi or --agent claude"
command -v jq >/dev/null || die "jq is not installed"

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
rules=$repo/rules/working-rules.md
[[ -f $rules ]] || die "no $rules: run this script from a practice checkout"

if [[ $agent == pi ]]; then
  skills_dir=$HOME/.agents/skills
  context=$HOME/.pi/agent/AGENTS.md
  settings=$HOME/.pi/agent/settings.json
else
  skills_dir=$HOME/.claude/skills
  context=$HOME/.claude/CLAUDE.md
  settings=$HOME/.claude/settings.json
fi

did=0
act() { # act <what> <command...>: print it; run it only with --apply
  local what=$1
  shift
  did=$((did + 1))
  if ((apply)); then
    echo "done:  $what"
    "$@"
  else
    echo "would: $what"
  fi
}

# A JSON settings file: make it if absent, rewrite it through a temp file.
json_edit() { # json_edit <file> <jq args...>
  local file=$1 tmp
  shift
  mkdir -p "$(dirname "$file")"
  [[ -f $file ]] || echo '{}' >"$file"
  tmp=$(mktemp "$file.XXXXXX")
  jq "$@" "$file" >"$tmp"
  mv "$tmp" "$file"
}

if ((uninstall)); then
  # Undo the install: remove only what this script adds, found by what points into this checkout.
  for s in "$repo"/skills/*/; do
    link=$skills_dir/$(basename "$s")
    if [[ -L $link && $(readlink -f "$link") == "$(readlink -f "$s")" ]]; then
      act "remove skill link $link" rm -- "$link"
    fi
  done
  import="@$rules"
  import=${import/#@$HOME/@\~}
  if [[ -f $context ]] && grep -qxF "$import" "$context"; then
    act "remove the operator line and the rules import from $context" bash -c '
      tmp=$(mktemp "$1.XXXXXX")
      grep -vxF -e "$2" -e "$3" "$1" >"$tmp" || true
      mv "$tmp" "$1"' _ "$context" "$import" "The operator is me, the person who runs this session."
  fi
  if [[ $agent == claude ]]; then
    gates=$repo/gates
    mapfile -t names < <(jq -r '.PreToolUse[].hooks[].command | sub("^~/.claude/hooks/"; "")' "$gates/gates.json")
    names+=(block-test-weakening.py nudge-prompt.sh)
    cmds=$(jq -c '[.PreToolUse[].hooks[].command, .UserPromptSubmit[].hooks[].command]' "$gates/gates.json")
    if [[ -f $settings ]] && jq -e --argjson c "$cmds" '[.hooks // {} | .[]? | .[]? | .hooks[]?.command] | any(. as $x | $c | index($x))' "$settings" >/dev/null; then
      act "unregister the practice hooks in $settings" json_edit "$settings" --argjson c "$cmds" '
        if .hooks then .hooks |= (map_values(map(.hooks |= map(select(.command as $x | $c | index($x) | not))) | map(select(.hooks | length > 0)))) else . end'
    fi
    for n in "${names[@]}"; do
      [[ -f $HOME/.claude/hooks/$n ]] && act "remove hook copy $n" rm -- "$HOME/.claude/hooks/$n"
    done
  else
    adapter=$repo/adapters/pi
    if [[ -f $settings ]] && jq -e --arg a "$adapter" '(.extensions // []) | index($a)' "$settings" >/dev/null; then
      act "unload the Pi adapter in $settings" json_edit "$settings" --arg a "$adapter" '.extensions -= [$a]'
    fi
  fi
  if ((did == 0)); then
    echo "install: nothing to remove for $agent"
  elif ((apply)); then
    echo "install: $did change(s) made. Your own skills, settings and hooks were not touched."
  else
    echo "install: $did change(s) pending. Nothing was changed. To make them: $0 --agent $agent --uninstall --apply"
  fi
  exit 0
fi

# 1. Skills: one link for each skill folder. A name that is already taken by something else is left alone.
for s in "$repo"/skills/*/; do
  name=$(basename "$s")
  link=$skills_dir/$name
  if [[ -L $link && $(readlink -f "$link") == "$(readlink -f "$s")" ]]; then
    continue
  elif [[ -e $link || -L $link ]]; then
    echo "skip:  $link exists and is not a link to this checkout"
  else
    act "link skill $name" bash -c 'mkdir -p "$1" && ln -s "$2" "$3"' _ "$skills_dir" "${s%/}" "$link"
  fi
done

# 2. The instructions file: who the operator is, and the import of the working rules.
import="@$rules"
import=${import/#@$HOME/@\~}
if [[ -f $context ]] && grep -qF "rules/working-rules.md" "$context"; then
  :
else
  act "add the operator line and the rules import to $context" bash -c '
    mkdir -p "$(dirname "$1")"
    printf "\nThe operator is me, the person who runs this session.\n\n%s\n" "$2" >>"$1"' _ "$context" "$import"
fi

if [[ $agent == claude ]]; then
  # 3. The guard hooks: copies, so a second run refreshes them.
  gates=$repo/gates
  mapfile -t names < <(jq -r '.PreToolUse[].hooks[].command | sub("^~/.claude/hooks/"; "")' "$gates/gates.json")
  names+=(block-test-weakening.py)
  ((nudge)) && names+=(nudge-prompt.sh)
  for n in "${names[@]}"; do
    live=$HOME/.claude/hooks/$n
    if [[ -f $live ]] && cmp -s "$gates/$n" "$live"; then
      continue
    fi
    act "copy hook $n to ~/.claude/hooks" bash -c 'mkdir -p "$(dirname "$2")" && cp "$1" "$2"' _ "$gates/$n" "$live"
  done
  # 4. Register each hook that settings.json does not name yet.
  missing=$(jq -n --slurpfile g "$gates/gates.json" --slurpfile s <([[ -f $settings ]] && cat "$settings" || echo '{}') '
    ([$s[0].hooks.PreToolUse // [] | .[].hooks[].command]) as $have
    | [$g[0].PreToolUse[] | select(.hooks[0].command as $c | $have | index($c) | not)] | length')
  if ((missing > 0)); then
    act "register $missing guard hook(s) in $settings" json_edit "$settings" --slurpfile g "$gates/gates.json" '
      (.hooks.PreToolUse // []) as $cur
      | ([$cur[].hooks[].command]) as $have
      | .hooks.PreToolUse = $cur + [$g[0].PreToolUse[] | select(.hooks[0].command as $c | $have | index($c) | not)]'
  fi
  if ((nudge)); then
    has=$([[ -f $settings ]] && jq -r '[.hooks.UserPromptSubmit // [] | .[].hooks[].command] | map(select(endswith("nudge-prompt.sh"))) | length' "$settings" || echo 0)
    if ((has == 0)); then
      act "register the prompt nudge in $settings" json_edit "$settings" --slurpfile g "$gates/gates.json" \
        '.hooks.UserPromptSubmit = ((.hooks.UserPromptSubmit // []) + $g[0].UserPromptSubmit)'
    fi
  fi
else
  # 3. The adapter runs the guards from this checkout: no copy.
  adapter=$repo/adapters/pi
  if [[ -f $settings ]] && jq -e --arg a "$adapter" '(.extensions // []) | index($a)' "$settings" >/dev/null; then
    :
  else
    # shellcheck disable=SC2016
    act "load the Pi adapter in $settings" json_edit "$settings" --arg a "$adapter" \
      '.extensions = ((.extensions // []) + [$a] | unique)'
  fi
fi

if ((did == 0)); then
  echo "install: nothing to do, $agent is already set up"
elif ((apply)); then
  echo "install: $did change(s) made. Check with: $repo/gates/check-live.sh"
else
  again="$0 --agent $agent --apply"
  ((nudge)) && again+=" --nudge"
  echo "install: $did change(s) pending. Nothing was changed. To make them: $again"
fi
