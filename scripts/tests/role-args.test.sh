#!/usr/bin/env bash
# Tests for skills/herdr/assets/role-args.sh: the sheet's rules, and a template's command starting claude with them.
#   scripts/tests/role-args.test.sh
set -Eeuo pipefail
unset HC_TERMINAL_ID KOMPUTA_HARNESS # the script reads the terminal's label and the harness; a test must not

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../.." && pwd)
script=$repo/skills/herdr/assets/role-args.sh
root=$(mktemp -d "${TMPDIR:-/tmp}/role-args-test.XXXXXX")
trap 'rm -rf -- "$root"' EXIT

mkdir -p "$root/bin" "$root/home/.config/herdr-core" "$root/piagent"
cp "$script" "$root/home/.config/herdr-core/role-args"
cp "$repo/skills/herdr/assets/agent.sh" "$root/home/.config/herdr-core/agent"
printf '#!/bin/sh\nprintf "%%s\\n" "$*"\n' >"$root/bin/claude"
# shellcheck disable=SC2016 # the stub expands it when it runs
printf '#!/bin/sh\nprintf "pi %%s|%%s\\n" "$*" "$KOMPUTA_HARNESS"\n' >"$root/bin/pi"
chmod +x "$root/bin/claude" "$root/bin/pi"
# Pi's own sheet maps the aliases to Pi model IDs, as the pstack Pi extension reads it.
printf '# pi sheet\npi models: sonnet=prov/sonnet-x, opus = prov/opus-y\n' >"$root/piagent/pstack-models.md"
export PI_CODING_AGENT_DIR=$root/piagent

sheet=$root/sheet.md
cat >"$sheet" <<'SHEET'
lead: opus @high
feature, refactoring: sonnet
bug-fix: sonnet @low
bug-fix report: haiku
judgment and prose: opus
broken: not a model!
auto-role: auto
default effort: medium
SHEET

fail=0
expect() {
  local name=$1 want=$2 got=$3
  if [[ $got == "$want" ]]; then printf 'ok    %s\n' "$name"; else
    printf 'FAIL  %s\n      want: %s\n      got:  %s\n' "$name" "$want" "$got"
    fail=1
  fi
}
run() { PSTACK_MODELS=$sheet "$script" "$@" 2>/dev/null; }

expect 'a role in a multi-role line' '--model sonnet --effort medium' "$(run refactoring)"
expect 'default effort fills a value with none' '--model opus --effort medium' "$(run 'judgment and prose')"
expect 'own @effort beats default effort; a role that prefixes another gets its own line' '--model sonnet --effort low' "$(run bug-fix)"
expect 'a longer name does not match a shorter line' '' "$(run bug)"
expect 'no such line prints nothing' '' "$(run verifier)"
expect 'an unreadable value prints nothing' '' "$(run broken)"
expect 'auto prints nothing' '' "$(run auto-role)"
expect 'the first role with a line wins' '--model sonnet --effort medium' "$(run verifier feature)"
expect 'no sheet prints nothing' '' "$(PSTACK_MODELS=$root/none "$script" feature 2>/dev/null)"
expect 'no sheet says so on stderr' 'yes' "$(PSTACK_MODELS=$root/none "$script" feature 2>&1 >/dev/null | grep -q 'no model sheet' && echo yes)"
sed -i 's/^default effort: medium/default effort: session/' "$sheet"
expect 'default effort: session adds no effort' '--model opus' "$(run 'judgment and prose')"

# A template's command, through sh -c, with a stub claude that prints its argv.
cmd=$(sed -n 's/^command: //p' "$repo/skills/herdr/assets/templates/reviewer.md")
expect 'the reviewer template starts claude with the sheet line' '--model opus' \
  "$(HOME=$root/home PATH=$root/bin:$PATH PSTACK_MODELS=$sheet sh -c "$cmd")"

# A move-up and a role label come from the terminal's labels: a stub hc prints them.
# shellcheck disable=SC2016 # the stub expands it when it runs
printf '#!/bin/sh\nprintf "%%s\\n" "$HC_STUB_LABELS"\n' >"$root/bin/hc"
chmod +x "$root/bin/hc"
printf 'verifier: sonnet @high\n' >>"$sheet"
withlabels() { HC_TERMINAL_ID=t9 HC_STUB_LABELS=$1 PATH=$root/bin:$PATH PSTACK_MODELS=$sheet "$script" "${@:2}" 2>/dev/null; }
expect 'a model label moves the worker up' '--model fable --effort max' "$(withlabels '{"labels":{"model":"fable @max"}}' feature)"
expect 'a role label tries its line first' '--model sonnet --effort high' "$(withlabels '{"labels":{"role":"verifier"}}' 'judgment and prose')"
expect 'no labels uses the template role' '--model opus' "$(withlabels '{"labels":{}}' 'judgment and prose')"

# jq missing: the labels cannot be read; say so on stderr and use the sheet. A PATH with the stubs and bash only has no jq.
mkdir -p "$root/nojq"
ln -s "$(command -v bash)" "$root/nojq/bash"
ln -s "$(command -v sed)" "$root/nojq/sed"
ln -s "$(command -v head)" "$root/nojq/head"
ln -s "$root/bin/hc" "$root/nojq/hc"
nojq=$(HC_TERMINAL_ID=t9 HC_STUB_LABELS='{"labels":{"model":"fable"}}' PATH=$root/nojq PSTACK_MODELS=$sheet "$script" feature 2>&1)
expect 'no jq: warns that labels cannot be read, and uses the sheet' \
  "role-args: jq is not on PATH, so the labels model= and role= cannot be read; using the sheet
--model sonnet" "$nojq"

# A repo sheet and the local model. The health URL is a file:// URL, so curl reads a file; a missing file is a dead server.
mkdir -p "$root/repo/.claude"
git -C "$root/repo" init -q
printf 'bug-fix: local\nfeature: opus\n' >"$root/repo/.claude/models.md"
cfg=$root/local-model.json
printf '{"model":"codegen","env":{"LOCAL_MODEL_HEALTH_URL":"file://%s/health.json"}}\n' "$root" >"$cfg"
printf '{"status":"ok","loaded":true}\n' >"$root/health.json"
inrepo() { (cd "$root/repo" && PSTACK_MODELS=$sheet LOCAL_MODEL_SETTINGS=$cfg "$script" "$@" 2>/dev/null); }
expect 'a repo sheet line wins over the sheet' '--model opus' "$(inrepo feature)"
expect 'local, up and free, starts claude on the local model' "--model codegen --settings $cfg" "$(inrepo bug-fix)"
rm "$root/health.json"
expect 'local, down, falls back to the sheet line' '--model sonnet --effort low' "$(inrepo bug-fix)"
expect 'local, down, says why on stderr' 'yes' \
  "$(cd "$root/repo" && PSTACK_MODELS=$sheet LOCAL_MODEL_SETTINGS=$cfg "$script" bug-fix 2>&1 >/dev/null | grep -q 'is down or not loaded' && echo yes)"
printf '{"status":"ok","loaded":true}\n' >"$root/health.json"

# hc stub that answers `hc get`, `hc ls --label backend=local` and `hc label`.
cat >"$root/bin/hc" <<'HC'
#!/bin/sh
case $1 in
get) printf '%s\n' "$HC_STUB_LABELS" ;;
ls) printf '%s\n' "$HC_STUB_LOCAL" ;;
label) printf '%s\n' "$*" >>"$HC_STUB_LOG" ;;
esac
HC
asworker() {
  (cd "$root/repo" && HC_TERMINAL_ID=t9 HC_STUB_LABELS=$1 HC_STUB_LOCAL=$2 HC_STUB_LOG=$root/hc.log PATH=$root/bin:$PATH \
    PSTACK_MODELS=$sheet LOCAL_MODEL_SETTINGS=$cfg "$script" "${@:3}" 2>/dev/null)
}
expect 'local, free, labels a template worker backend=local' "--model codegen --settings $cfg|label t9 backend=local" \
  "$(asworker '{"labels":{},"template":"fixer"}' '{"terminals":[]}' bug-fix)|$(cat "$root/hc.log")"
: >"$root/hc.log"
expect 'local, free, leaves a terminal with no template unlabelled' "--model codegen --settings $cfg|" \
  "$(asworker '{"labels":{},"template":null}' '{"terminals":[]}' bug-fix)|$(cat "$root/hc.log")"
expect 'local, busy in another terminal, falls back to the sheet line' '--model sonnet --effort low' \
  "$(asworker '{"labels":{}}' '{"terminals":[{"address":"t2","state":"live"}]}' bug-fix)"
expect 'local, exited terminal with backend=local does not block a new worker' "--model codegen --settings $cfg" \
  "$(asworker '{"labels":{}}' '{"terminals":[{"address":"t2","state":"exited"}]}' bug-fix)"
expect 'a model=local label runs the local model' "--model codegen --settings $cfg" \
  "$(asworker '{"labels":{"model":"local"}}' '{"terminals":[]}' feature)"

# Pi: the same role lines; an alias becomes a Pi model ID through a `pi models:` line, and an effort is --thinking.
runpi() { PSTACK_MODELS=$sheet "$script" --harness pi "$@" 2>/dev/null; }
expect 'pi: an alias maps through Pi'"'"'s sheet' '--model prov/opus-y' "$(runpi 'judgment and prose')"
expect 'pi: an effort is --thinking' '--model prov/sonnet-x --thinking low' "$(runpi bug-fix)"
expect 'pi: an alias with no mapping passes as it is' '--model haiku' "$(runpi 'bug-fix report')"
expect 'pi: KOMPUTA_HARNESS=pi chooses Pi' '--model prov/sonnet-x --thinking low' \
  "$(KOMPUTA_HARNESS=pi PSTACK_MODELS=$sheet "$script" bug-fix 2>/dev/null)"
expect 'pi: an unknown harness is wrong arguments' '2' "$(PSTACK_MODELS=$sheet "$script" --harness vim feature >/dev/null 2>&1 || echo $?)"
printf 'pi models: opus=repo/opus-z\n' >>"$root/repo/.claude/models.md"
expect 'pi: the repo sheet'"'"'s mapping wins' '--model repo/opus-z' "$(cd "$root/repo" && runpi feature)"
expect 'pi: local runs on claude only, so the sheet line is used' '--model prov/sonnet-x --thinking low' \
  "$(cd "$root/repo" && LOCAL_MODEL_SETTINGS=$cfg runpi bug-fix)"
expect 'pi: a model label may be a full Pi ID' '--model openrouter/vendor/model-1 --thinking high' \
  "$(HC_TERMINAL_ID=t9 HC_STUB_LABELS='{"labels":{"model":"openrouter/vendor/model-1 @high"}}' PATH=$root/bin:$PATH \
    PSTACK_MODELS=$sheet "$script" --harness pi feature 2>/dev/null)"

# The launcher: a template's command, through sh -c, picks the harness from the label, then KOMPUTA_HARNESS, then claude.
cmd=$(sed -n 's/^command: //p' "$repo/skills/herdr/assets/templates/fixer.md")
launch() { (cd "$root" && HOME=$root/home PATH=$root/bin:$PATH PSTACK_MODELS=$sheet "$@" sh -c "$cmd" 2>/dev/null); }
expect 'launcher: claude by default, as the templates ran before' '--model sonnet --effort low' "$(launch env -u KOMPUTA_HARNESS)"
expect 'launcher: KOMPUTA_HARNESS=pi starts pi and exports the harness' 'pi --model prov/sonnet-x --thinking low|pi' \
  "$(launch env KOMPUTA_HARNESS=pi)"
expect 'launcher: the harness label wins over the environment' 'pi --model prov/sonnet-x --thinking low|pi' \
  "$(launch env KOMPUTA_HARNESS=claude HC_TERMINAL_ID=t9 HC_STUB_LABELS='{"labels":{"harness":"pi"}}')"
# shellcheck disable=SC2310 # the exit code is the answer
expect 'launcher: an unknown harness exits 2' '2' "$(launch env KOMPUTA_HARNESS=vim >/dev/null || echo $?)"

exit "$fail"
