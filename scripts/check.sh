#!/usr/bin/env bash
# Runs every check in this repo. CI runs this same command.
#   scripts/check.sh
# It finds scripts and tests from git, so a new one is checked with no edit
# here. It runs the steps in parallel, prints each step's output together in
# the order below, then names each step that failed. Timing-sensitive steps run alone, after the parallel steps settle.
# Exit 0: all steps passed. 1: a step failed. 2: wrong arguments.
set -Eeuo pipefail
shopt -s inherit_errexit
trap 'printf "%s: line %d: %s exited %d\n" "${0##*/}" "$LINENO" "$BASH_COMMAND" "$?" >&2' ERR

(($# == 0)) || {
  printf 'usage: scripts/check.sh\n' >&2
  exit 2
}
cd -- "$(git rev-parse --show-toplevel)"

# A workstation's git settings must not change a result. CI has none.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null

out=$(mktemp -d "${TMPDIR:-/tmp}/check.XXXXXX")
trap 'rm -rf -- "$out"' EXIT

# launch <id> <command...>: runs it in the background; its output and exit code go to $out/<id>.
launch() {
  local id=$1
  shift
  (
    rc=0
    "$@" >"$out/$id.log" 2>&1 || rc=$?
    echo "$rc" >"$out/$id.rc"
  ) &
}
# collect <id>: waits for it, prints its output, returns its exit code.
collect() {
  local id=$1
  until [[ -f $out/$id.rc ]]; do wait -n 2>/dev/null || sleep 0.1; done
  cat -- "$out/$id.log"
  return "$(<"$out/$id.rc")"
}

names=() ids=()
n=0
step() {
  local name=$1
  shift
  n=$((n + 1))
  names+=("$name") ids+=("s$n")
  launch "s$n" "$@"
}

# run_all <script...>: runs each test script in parallel; fails when any does.
# Each script's output stays together, in the order given.
run_all() {
  local g=$RANDOM$RANDOM i=0 rc=0 t
  for t in "$@"; do
    i=$((i + 1))
    launch "$g-$i" "./$t"
  done
  for ((j = 1; j <= i; j++)); do
    # shellcheck disable=SC2310 # collect returns the step's exit code; it is read here, not by set -e
    collect "$g-$j" || rc=1
  done
  return "$rc"
}

# Tools come through uv at a fixed age, so a workstation and CI run the same
# versions and a release gets seven days before it reaches a check.
tool() { uvx --exclude-newer "7 days" "$@"; }

files=()
while IFS= read -r -d '' f; do
  # archive/ holds retired work. Only the scrub check reads it.
  [[ $f == archive/* ]] && continue
  [[ -f $f && ! -L $f ]] && files+=("$f")
done < <(git ls-files -z --cached --others --exclude-standard)

scripts=() tests=()
for f in "${files[@]}"; do
  [[ $f == *.test.sh ]] && tests+=("$f")
  # head reads a binary file as bytes, so one with no shebang drops out here.
  if LC_ALL=C head -n 1 -- "$f" | LC_ALL=C grep -q -E '^#!.*[/ ](ba)?sh( |$)'; then
    scripts+=("$f")
  fi
done

run_tests() {
  run_all "${tests[@]}"
}

# Scrub check: in CI (or when SCRUB_DENYLIST is set, or the default denylist file exists), enforce the denylist strictly.
# On a fresh local devbox without a private denylist and with CI unset, warn and run the pattern-only scan.
run_scrub() {
  local denylist=${SCRUB_DENYLIST:-$HOME/.config/komputa/public-denylist.txt}
  if [[ -z ${SCRUB_DENYLIST-} && ! -f $denylist && -z ${CI-} ]]; then
    printf 'check: warning: no denylist at %s and SCRUB_DENYLIST is unset; running pattern-only scrub check\n' "$denylist" >&2
    : >"$out/empty-denylist"
    SCRUB_DENYLIST="$out/empty-denylist" scripts/scrub-check.sh
    return
  fi
  scripts/scrub-check.sh
}

# Keep skill frontmatter descriptions crisp (<= 45 words and <= 320 chars) so startup context stays lean.
skill_descriptions() {
  python3 -c '
import glob, re, sys
bad = 0
for p in sorted(glob.glob("skills/*/SKILL.md")):
    txt = open(p, encoding="utf-8").read()
    m = re.search(r"^description:\s*(.*?)(?=^[a-zA-Z0-9_-]+:|^---)", txt, re.M | re.S)
    if not m:
        print(f"check: {p}: missing frontmatter description", file=sys.stderr)
        bad = 1
        continue
    desc = " ".join(m.group(1).strip().strip("\"\x27").split())
    words, chars = len(desc.split()), len(desc)
    if words > 45 or chars > 320:
        print(f"check: {p}: description too long ({words} words, {chars} chars; max 45 words / 320 chars)", file=sys.stderr)
        bad = 1
sys.exit(bad)
'
}

# Every skill ships evals/trigger.json: a non-empty JSON array of {query, should_trigger} entries.
trigger_evals() {
  local d f rc=0
  for d in skills/*/; do
    [[ -d $d ]] || continue
    f="${d}evals/trigger.json"
    if [[ ! -f $f ]]; then
      printf 'check: missing %s\n' "$f" >&2
      rc=1
      continue
    fi
    if ! jq -e 'type == "array" and length > 0 and all(.[]; type == "object" and (.query | type == "string" and length > 0) and (.should_trigger | type == "boolean"))' "$f" >/dev/null 2>&1; then
      printf 'check: %s: expected a non-empty JSON array with query and should_trigger fields\n' "$f" >&2
      rc=1
    fi
  done
  return "$rc"
}

# The herdr skill, its templates and its role-args script name no model: the role's line in pstack-models.md sets it, so a model name here
# is a second home for the choice and it drifts.
no_model_names() {
  local f rc=0
  for f in "${files[@]}"; do
    [[ $f == skills/herdr/SKILL.md || $f == skills/herdr/assets/* ]] || continue
    if grep -n -i -E '\b(opus|sonnet|haiku|fable)\b' -- "$f"; then
      printf 'check: %s names a model; the role line in pstack-models.md sets it\n' "$f" >&2
      rc=1
    fi
  done
  return "$rc"
}

# The docs site's scripts and config: node reports a syntax error in each.
js_syntax() {
  local f rc=0
  for f in "${files[@]}"; do
    [[ $f == scripts/*.mjs ]] || continue
    node --check -- "$f" || rc=1
  done
  return "$rc"
}

# The local-only Herdr Operator Inbox mod: pure logic tests with plain Node.
herdr_checks() {
  [[ -f herdr/sitrep-live/logic.test.mjs ]] || return 0
  node --test herdr/sitrep-live/logic.test.mjs
}

# Dependency scan: Trivy over the lock files, same rules as the template's gate (template/scripts/gate.sh.jinja). HIGH or
# CRITICAL with a fix fails. Accept a finding in .trivyignore.yaml: each entry needs an id and a statement that says why.
# scripts/install-trivy.sh and scripts/trivy.pin are links to the template's own copies. The vulnerability database comes
# from a registry on each run; TRIVY_SKIP_DB_UPDATE=true scans offline with an earlier download in .gate/trivy.
trivy_scan() {
  local locks=() f ignore=.trivyignore.yaml
  while IFS= read -r f; do
    [[ -f $f ]] && locks+=("$f")
  done < <(git ls-files -- 'uv.lock' '*/uv.lock' 'package-lock.json' '*/package-lock.json' 'packages.lock.json' '*/packages.lock.json')
  ((${#locks[@]})) || return 0
  if [[ -f $ignore ]]; then
    local today
    today=$(date -u +%Y-%m-%d)
    awk -v today="$today" '
      function check() { if (open && !has) { printf "%s: line %d: the entry has no statement (the reason)\n", FILENAME, open; bad = 1 } }
      /^[[:space:]]*-[[:space:]]+id:/ { check(); open = NR; has = 0 }
      /^[[:space:]]+statement:[[:space:]]*[^[:space:]]/ { has = 1 }
      /^[[:space:]]+expired_at:[[:space:]]*["\047]?[0-9]{4}-[0-9]{2}-[0-9]{2}/ {
        match($0, /[0-9]{4}-[0-9]{2}-[0-9]{2}/)
        d = substr($0, RSTART, RLENGTH)
        if (d < today) {
          printf "%s: line %d: expired_at %s is in the past (today %s)\n", FILENAME, NR, d, today
          bad = 1
        }
      }
      END { check(); exit bad }
    ' "$ignore" >&2 || {
      printf 'check: %s: give each entry a statement and remove or renew any past expired_at date\n' "$ignore" >&2
      return 1
    }
  fi
  local trivy copy=.gate/trivy-scan
  trivy=$(scripts/install-trivy.sh) || return 1
  rm -rf -- "$copy"
  for f in "${locks[@]}"; do
    mkdir -p -- "$copy/$(dirname -- "$f")"
    cp -- "$f" "$copy/$f"
  done
  local args=(fs --scanners vuln --include-dev-deps --severity "HIGH,CRITICAL" --ignore-unfixed --exit-code 1 --no-progress
    --skip-version-check --disable-telemetry --cache-dir .gate/trivy)
  [[ ! -f $ignore ]] || args+=(--ignorefile "$PWD/$ignore")
  timeout 600 "$trivy" "${args[@]}" "$copy" || {
    printf 'check: a lock file has a HIGH or CRITICAL vulnerability with a fix (named above), or Trivy could not get its database. Upgrade the package, or accept the finding with a reason in %s\n' "$ignore" >&2
    return 1
  }
}

step scrub run_scrub
step 'no model names' no_model_names
step shellcheck tool --from shellcheck-py shellcheck -- "${scripts[@]}"
# actionlint reads the workflows and runs shellcheck on their `run:` text. actionlint-py downloads the pinned
# actionlint release when it first runs.
step actionlint tool --from 'actionlint-py==1.7.12.25' actionlint
step shfmt tool --from shfmt-py shfmt -d -- "${scripts[@]}"
step 'ruff format' tool ruff format --check .
step 'ruff check' tool ruff check .
step 'js syntax' js_syntax
step 'herdr mod' herdr_checks
step 'skill refs' scripts/check-skill-refs.sh
step 'skill descriptions' skill_descriptions
step 'trigger evals' trigger_evals
# The process playbooks: structure always; named skills against the installed ones where any are found.
step 'playbooks' python3 scripts/playbooks.py check
step 'doc claims' python3 scripts/doc-claims-check.py
step 'trivy' trivy_scan
step 'shell tests' run_tests

# settle <id>: waits until the step has ended.
settle() {
  until [[ -f $out/$1.rc ]]; do wait -n 2>/dev/null || sleep 0.1; done
}
for id in "${ids[@]}"; do
  settle "$id"
done
# SkillSpector over skills/: static analysis only, no model, no network. Accepted findings: .skillspector-baselines/.
# Runs alone after parallel steps settle so CPU contention does not trip its 5 s per-file limit (#490).
step 'skill scan' scripts/skill-scan.sh
settle "${ids[-1]}"

failed=()
for i in "${!ids[@]}"; do
  printf '\n== %s\n' "${names[$i]}"
  # shellcheck disable=SC2310 # same
  collect "${ids[$i]}" || failed+=("${names[$i]}")
done

printf '\n'
if ((${#failed[@]})); then
  printf 'check: failed: %s\n' "$(
    IFS=,
    printf '%s' "${failed[*]}"
  )" >&2
  exit 1
fi
printf 'check: all steps passed\n'
