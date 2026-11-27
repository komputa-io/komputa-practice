#!/usr/bin/env bash
# Tests for scripts/playbooks.py with a small source file and fake skill roots.
#   scripts/tests/playbooks.test.sh
set -Eeuo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../.." && pwd)
root=$(mktemp -d "${TMPDIR:-/tmp}/playbooks-test.XXXXXX")
trap 'rm -rf -- "$root"' EXIT
mkdir -p "$root/skills/poteto-mode/playbooks" "$root/skills/alpha" "$root/skills/beta" "$root/skills/gamma"
for s in alpha beta gamma; do printf -- '---\nname: %s\n---\n' "$s" >"$root/skills/$s/SKILL.md"; done

touch "$root/skills/poteto-mode/playbooks/feature.md"
source_with() { # source_with SKILL CLAIM-KEY [PSTACK-STEM]
  cat >"$root/p.toml" <<TOML
[[scenario]]
id = "demo"
title = "Demo"
tier = 1
pstack = "${3:-feature}"
triggers = ["demo"]
why = "A mistake costs time."
[[scenario.step]]
do = "Do the thing."
skill = "pl:$1"
after = "Trace the affected subsystem."
[covered]
"$2" = "On purpose."
[standalone]
"x" = "On purpose."
TOML
  skills_with "$1" "${4:-Developer}"
}
skills_with() { # skills_with SKILL ROLE: the one entry that source_with's step needs
  cat >"$root/s.toml" <<TOML
[skill.$1]
role = "$2"
value = "What you get."
how = "How it works."
when = "When to use it."
example = "Say this."
TOML
}
run() {
  rm -rf -- "$root/agents"
  PLAYBOOK_SOURCE=$root/p.toml python3 "$repo/scripts/playbooks.py" agents "$root/agents"
  PLAYBOOK_SOURCE=$root/p.toml python3 "$repo/scripts/playbooks.py" nudge "$root/nudge.json"
  PLAYBOOK_SKILLS=$root/s.toml PLAYBOOK_NUDGE_FILE=$root/nudge.json PLAYBOOK_AGENTS_DIR=$root/agents PLAYBOOK_SOURCE=$root/p.toml python3 "$repo/scripts/playbooks.py" check --skills-root "$root/skills" 2>&1
}

fail=0
expect() { # expect NAME WANT-EXIT PATTERN OUTPUT-EXIT-FILE
  local name=$1 want=$2 pat=$3 out rc=0
  # shellcheck disable=SC2310 # run's exit code is read here, not by set -e
  out=$(run) || rc=$?
  if [[ $rc == "$want" ]] && grep -q -- "$pat" <<<"$out"; then
    echo "ok    $name"
  else
    echo "FAIL  $name (exit $rc): $out"
    fail=1
  fi
}

source_with alpha beta
expect "a named skill that exists passes, and the unclaimed one is listed" 0 "gamma"
source_with missing beta
expect "a named skill that is not installed fails" 1 "missing, which is not installed"
source_with alpha alpha
expect "a skill both in a scenario and standalone fails" 1 "both in a scenario and in"
source_with alpha beta nope
expect "a pstack stem that is no poteto-mode playbook fails" 1 "'nope' is not a poteto-mode playbook"
source_with alpha "al*"
expect "a covered glob that claims a named skill fails" 1 "both in a scenario and in"
source_with alpha beta
skills_with beta Developer
expect "a named skill with no entry in skills.toml fails" 1 "alpha is named in a step and has no entry"
expect "an entry for a skill that no step names fails" 1 "entry for beta, which no step names"
source_with alpha beta
skills_with alpha Wizard
expect "an entry with an unknown role fails" 1 "role 'Wizard' is not one of"
source_with alpha beta
sed -i '/^how = /d' "$root/s.toml"
expect "an entry with a missing field fails" 1 "alpha: how is empty or missing"
source_with alpha beta
PLAYBOOK_SOURCE=$root/p.toml python3 "$repo/scripts/playbooks.py" pages "$root/out"
# shellcheck disable=SC2016 # the backticks are literal page text
if grep -qF 'Do the thing. Skill: [`alpha`](/reference/playbook-skills#alpha)' "$root/out/demo.md" && grep -q '(/guides/playbooks/demo)' "$root/out/index.md"; then
  echo "ok    pages writes a scenario page with its step and a linked skill, and an index that links it"
else
  echo "FAIL  pages"
  fail=1
fi
PLAYBOOK_SKILLS=$root/s.toml PLAYBOOK_SOURCE=$root/p.toml python3 "$repo/scripts/playbooks.py" skills "$root/skills.md"
usage=$(PLAYBOOK_SOURCE=$root/p.toml python3 "$repo/scripts/playbooks.py" usage)
# shellcheck disable=SC2016 # the backticks are literal page text
if grep -qF '## Developer' "$root/skills.md" && grep -qF '**How it works.** How it works.' "$root/skills.md" && grep -qF '### `alpha`' "$root/skills.md" && grep -qF '[Demo](/guides/playbooks/demo), step 1:' "$root/skills.md" \
  && grep -qF '"alpha": "[Demo](/guides/playbooks/demo), step 1"' <<<"$usage"; then
  echo "ok    a skill's entry links back to the playbook that uses it"
else
  echo "FAIL  skills page"
  fail=1
fi
PLAYBOOK_SOURCE=$root/p.toml python3 "$repo/scripts/playbooks.py" agents "$root/agents"
if grep -qF 'extends: [feature]' "$root/agents/demo.md" && grep -qF '**After** "Trace the affected subsystem."' "$root/agents/demo.md"; then
  echo "ok    agents writes a pstack project playbook that extends the base and anchors the step"
else
  echo "FAIL  agents"
  fail=1
fi
if grep -qF '"triggers": [' "$root/nudge.json" && grep -qF '"id": "demo"' "$root/nudge.json"; then
  echo "ok    nudge writes the rules with each scenario's id and triggers"
else
  echo "FAIL  nudge"
  fail=1
fi
exit "$fail"
