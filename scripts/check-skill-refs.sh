#!/usr/bin/env bash
# check-skill-refs.sh [skill-dir ...]: verify cross-references inside `skills/`
# (`house-<name>` and `plugin:skill` backticked pointers per skills/CONVENTIONS.md).
# Checks local repo `skills/` unconditionally; checks `plugin:skill` against installed
# Claude Code plugins when present.
# Exit codes: 0 no errors; 1 broken skill reference.
set -Eeuo pipefail
shopt -s inherit_errexit
trap 'printf "%s: line %d: %s exited %d\n" "${0##*/}" "$LINENO" "$BASH_COMMAND" "$?" >&2' ERR

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/skills"
config="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
installed="$config/plugins/installed_plugins.json"

if [[ $# -gt 0 ]]; then
  dirs=("$@")
else
  mapfile -t dirs < <(find "$root" -mindepth 1 -maxdepth 1 -type d | sort)
fi
[[ ${#dirs[@]} -gt 0 ]] || {
  echo "skill refs: no skills found"
  exit 0
}

errors=0 warnings=0

# install_path <plugin>: active install path of an installed Claude plugin, or empty.
install_path() {
  [[ -f "$installed" ]] && command -v jq >/dev/null || return 0
  jq -r --arg p "$1" '.plugins | to_entries[]
    | select(.key | split("@")[0] == $p) | .value[0].installPath' "$installed" | head -1
}

for dir in "${dirs[@]}"; do
  skill=$(basename "$dir")
  # shellcheck disable=SC2016 # backticks in the grep pattern are literal Markdown
  while IFS=: read -r file line ref; do
    if [[ $ref == house-* ]]; then
      [[ $ref == "$skill" ]] && continue
      if [[ ! -d "$root/$ref" ]]; then
        echo "ERROR ${file#"$root"/}:$line names \`$ref\`, which does not exist in skills/"
        errors=$((errors + 1))
      fi
      continue
    fi
    plugin=${ref%%:*} name=${ref#*:}
    if [[ -f "$installed" ]]; then
      path=$(install_path "$plugin")
      if [[ -z "$path" ]]; then
        echo "warn  ${file#"$root"/}:$line names \`$ref\`: $plugin is not an installed plugin"
        warnings=$((warnings + 1))
      elif [[ -z "$(find "$path" -path "*/$name/SKILL.md" -print -quit 2>/dev/null)" ]]; then
        echo "ERROR ${file#"$root"/}:$line names \`$ref\`: $plugin has no skill $name"
        errors=$((errors + 1))
      fi
    fi
  done < <(grep -rnoE '`([a-z0-9-]+:[a-z0-9-]+|house-[a-z0-9-]+)`' "$dir" --include='*.md' \
    | sed -E 's/`//g' || true)
done

if [[ ! -f "$installed" ]]; then
  echo "skill refs: no $installed — plugin:skill refs skipped (local house-* refs still checked)"
fi
echo "skill refs: $errors error(s), $warnings warning(s)"
[[ "$errors" -eq 0 ]]
