#!/usr/bin/env bash
# Install the practice for one agent (or all): link the skills, import the working rules, and load the guards.
# A dry run by default: it prints each change and changes nothing. Add --apply to make them.
#   scripts/install.sh --agent antigravity|pi|claude|all [--apply] [--nudge]
#   scripts/install.sh --agent antigravity|pi|claude|all --uninstall [--apply]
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
      (($# >= 2)) || die "--agent needs antigravity, pi, claude, or all"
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
    *) die "unknown option $1 (use --agent antigravity|pi|claude|all, --apply, --nudge, --uninstall)" ;;
  esac
  shift
done
[[ $agent == antigravity || $agent == pi || $agent == claude || $agent == all ]] || die "give --agent antigravity, pi, claude, or all"
command -v jq >/dev/null || die "jq is not installed"

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
rules=$repo/rules/working-rules.md
[[ -f $rules ]] || die "no $rules: run this script from a practice checkout"

gemini_dir=${GEMINI_CONFIG_DIR:-$HOME/.gemini/config}
pi_dir=${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}
claude_dir=${CLAUDE_CONFIG_DIR:-$HOME/.claude}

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

# A JSON settings file: make it if absent, rewrite atomically through a temp file cleaned up on error.
json_edit() { # json_edit <file> <jq args...>
  local file=$1 tmp
  shift
  mkdir -p "$(dirname "$file")"
  [[ -f $file ]] || echo '{}' >"$file"
  tmp=$(mktemp "$file.XXXXXX")
  if jq "$@" "$file" >"$tmp"; then
    mv "$tmp" "$file"
  else
    rm -f -- "$tmp"
    return 1
  fi
}

install_skills() {
  local skills_dir=$1 s name link
  for s in "$repo"/skills/*/; do
    name=$(basename "$s")
    link=$skills_dir/$name
    if [[ -L $link && $(readlink -f "$link") == "$(readlink -f "$s")" ]]; then
      continue
    elif [[ -e $link || -L $link ]]; then
      echo "skip:  $link exists and is not a link to this checkout"
    else
      act "link skill $name into $skills_dir" bash -c 'mkdir -p "$1" && ln -s "$2" "$3"' _ "$skills_dir" "${s%/}" "$link"
    fi
  done
}

uninstall_skills() {
  local skills_dir=$1 s link
  for s in "$repo"/skills/*/; do
    link=$skills_dir/$(basename "$s")
    if [[ -L $link && $(readlink -f "$link") == "$(readlink -f "$s")" ]]; then
      act "remove skill link $link" rm -- "$link"
    fi
  done
}

install_commands() {
  local cmds_dir=$1 src_dir=$repo/starter/practice-lite/.claude/commands f name link
  [[ -d $src_dir ]] || return 0
  for f in "$src_dir"/*.md; do
    [[ -f $f ]] || continue
    name=$(basename "$f")
    link=$cmds_dir/$name
    if [[ -L $link && $(readlink -f "$link") == "$(readlink -f "$f")" ]]; then
      continue
    elif [[ -e $link || -L $link ]]; then
      echo "skip:  $link exists and is not a link to this checkout"
    else
      act "link workflow command ${name%.md} into $cmds_dir" bash -c 'mkdir -p "$1" && ln -s "$2" "$3"' _ "$cmds_dir" "$f" "$link"
    fi
  done
}

uninstall_commands() {
  local cmds_dir=$1 src_dir=$repo/starter/practice-lite/.claude/commands f link
  [[ -d $src_dir ]] || return 0
  for f in "$src_dir"/*.md; do
    [[ -f $f ]] || continue
    link=$cmds_dir/$(basename "$f")
    if [[ -L $link && $(readlink -f "$link") == "$(readlink -f "$f")" ]]; then
      act "remove workflow command link $link" rm -- "$link"
    fi
  done
}

import_line() {
  local line="@$rules"
  printf '%s\n' "${line/#@$HOME/@\~}"
}

install_context_import() {
  local context=$1 imp
  imp=$(import_line)
  if [[ -f $context ]] && grep -qF "rules/working-rules.md" "$context"; then
    return 0
  fi
  act "add the operator line and the rules import to $context" bash -c '
    mkdir -p "$(dirname "$1")"
    printf "\nThe operator is me, the person who runs this session.\n\n%s\n" "$2" >>"$1"' _ "$context" "$imp"
}

uninstall_context_import() {
  local context=$1 imp
  imp=$(import_line)
  if [[ -f $context ]] && grep -qF "rules/working-rules.md" "$context"; then
    act "remove the operator line and the rules import from $context" bash -c '
      tmp=$(mktemp "$1.XXXXXX")
      grep -vxF -e "$2" -e "$3" "$1" >"$tmp" || true
      mv "$tmp" "$1"' _ "$context" "$imp" "The operator is me, the person who runs this session."
  fi
}

run_one() {
  local target=$1
  if [[ $target == antigravity ]]; then
    local plugin_link=$gemini_dir/plugins/komputa-practice
    local plugin_src=$repo/adapters/antigravity
    local agy_rules=$gemini_dir/AGENTS.md
    if ((uninstall)); then
      uninstall_skills "$gemini_dir/skills"
      uninstall_skills "$HOME/.agents/skills"
      uninstall_context_import "$agy_rules"
      if [[ -L $plugin_link && $(readlink -f "$plugin_link") == "$(readlink -f "$plugin_src")" ]]; then
        act "remove Antigravity plugin link $plugin_link" rm -- "$plugin_link"
      fi
    else
      install_skills "$gemini_dir/skills"
      install_skills "$HOME/.agents/skills"
      install_context_import "$agy_rules"
      if [[ -L $plugin_link && $(readlink -f "$plugin_link") == "$(readlink -f "$plugin_src")" ]]; then
        :
      elif [[ -e $plugin_link || -L $plugin_link ]]; then
        echo "skip:  $plugin_link exists and is not a link to this checkout"
      else
        act "link Antigravity plugin komputa-practice into $gemini_dir/plugins" \
          bash -c 'mkdir -p "$1" && ln -s "$2" "$3"' _ "$gemini_dir/plugins" "$plugin_src" "$plugin_link"
      fi
    fi
    return 0
  fi

  if [[ $target == pi ]]; then
    local context=$pi_dir/AGENTS.md
    local settings=$pi_dir/settings.json
    local adapter=$repo/adapters/pi
    if ((uninstall)); then
      uninstall_skills "$HOME/.agents/skills"
      uninstall_commands "$pi_dir/prompts"
      uninstall_context_import "$context"
      if [[ -f $settings ]] && jq -e --arg a "$adapter" '(.extensions // []) | index($a)' "$settings" >/dev/null; then
        act "unload the Pi adapter in $settings" json_edit "$settings" --arg a "$adapter" '.extensions -= [$a]'
      fi
    else
      install_skills "$HOME/.agents/skills"
      install_commands "$pi_dir/prompts"
      install_context_import "$context"
      if [[ -f $settings ]] && jq -e --arg a "$adapter" '(.extensions // []) | index($a)' "$settings" >/dev/null; then
        :
      else
        act "load the Pi adapter in $settings" json_edit "$settings" --arg a "$adapter" \
          '.extensions = ((.extensions // []) + [$a] | unique)'
      fi
    fi
    return 0
  fi

  # claude
  local skills_dir=$claude_dir/skills
  local cmds_dir=$claude_dir/commands
  local context=$claude_dir/CLAUDE.md
  local settings=$claude_dir/settings.json
  local hooks_dir=$claude_dir/hooks
  local gates=$repo/gates
  mapfile -t names < <(jq -r '(.PreToolUse[].hooks[].command | sub("^~/.claude/hooks/"; "")), (.helpers[]? // empty)' "$gates/gates.json" | sort -u)
  if ((uninstall)); then
    uninstall_skills "$skills_dir"
    uninstall_commands "$cmds_dir"
    uninstall_context_import "$context"
    names+=(nudge-prompt.sh)
    cmds=$(jq -c '[.PreToolUse[].hooks[].command, .UserPromptSubmit[].hooks[].command]' "$gates/gates.json")
    if [[ -f $settings ]] && jq -e --argjson c "$cmds" '[.hooks // {} | .[]? | .[]? | .hooks[]?.command] | any(. as $x | $c | index($x))' "$settings" >/dev/null; then
      act "unregister the practice hooks in $settings" json_edit "$settings" --argjson c "$cmds" '
        if .hooks then .hooks |= (map_values(map(.hooks |= map(select(.command as $x | $c | index($x) | not))) | map(select(.hooks | length > 0)))) else . end'
    fi
    for n in "${names[@]}"; do
      if [[ -f $hooks_dir/$n ]]; then
        act "remove hook copy $n" rm -- "$hooks_dir/$n"
      fi
    done
    if [[ -f $hooks_dir/gates.json ]]; then
      act "remove gates.json copy" rm -- "$hooks_dir/gates.json"
    fi
  else
    install_skills "$skills_dir"
    install_commands "$cmds_dir"
    install_context_import "$context"
    if ((nudge)); then names+=(nudge-prompt.sh); fi
    for n in "${names[@]}"; do
      local live=$hooks_dir/$n
      [[ -f $gates/$n ]] || continue
      if [[ -f $live ]] && cmp -s "$gates/$n" "$live"; then
        continue
      fi
      act "copy guard $n to $hooks_dir" bash -c 'mkdir -p "$(dirname "$2")" && cp "$1" "$2"' _ "$gates/$n" "$live"
    done
    if [[ -f $gates/gates.json ]] && ! cmp -s "$gates/gates.json" "$hooks_dir/gates.json" 2>/dev/null; then
      act "copy gates.json to $hooks_dir" bash -c 'mkdir -p "$(dirname "$2")" && cp "$1" "$2"' _ "$gates/gates.json" "$hooks_dir/gates.json"
    fi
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
  fi
}

if [[ $agent == all ]]; then
  for a in antigravity pi claude; do run_one "$a"; done
else
  run_one "$agent"
fi

if ((did == 0)); then
  if ((uninstall)); then
    echo "install: nothing to remove for $agent"
  else
    echo "install: nothing to do, $agent is already set up"
  fi
elif ((apply)); then
  if ((uninstall)); then
    echo "install: $did change(s) made. Your own skills, settings and hooks were not touched."
  else
    echo "install: $did change(s) made. Check with: $repo/gates/check-live.sh"
  fi
else
  again="$0 --agent $agent"
  if ((uninstall)); then again+=" --uninstall"; fi
  again+=" --apply"
  if ((nudge && ! uninstall)); then again+=" --nudge"; fi
  echo "install: $did change(s) pending. Nothing was changed. To make them: $again"
fi
