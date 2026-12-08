#!/usr/bin/env bash
# Tests for starter/practice-lite/.claude/hooks/guard.sh
# Exercises dangerous git, destructive deletes, credential reads, secret writes,
# Windows paths, safe commands, and every available JSON parser backend.
set -Eeuo pipefail
shopt -s inherit_errexit

ROOT=$(cd -- "$(dirname -- "$0")/../.." && pwd)
GUARD="$ROOT/starter/practice-lite/.claude/hooks/guard.sh"
[[ -x $GUARD ]] || {
  echo "FAIL: $GUARD is missing or not executable" >&2
  exit 1
}

pass=0
fail=0

run_guard() {
  local parser=$1 payload=$2
  local rc=0 stderr=""
  stderr=$(GUARD_JSON_PARSER="$parser" "$GUARD" <<<"$payload" 2>&1 >/dev/null) || rc=$?
  printf '%d\n%s' "$rc" "$stderr"
}

expect_block() {
  local name=$1 payload=$2 parser=${3:-auto}
  local out rc msg
  out=$(run_guard "$parser" "$payload")
  rc=${out%%$'\n'*}
  msg=${out#*$'\n'}
  if [[ $rc == 2 && $msg == *BLOCKED* ]]; then
    pass=$((pass + 1))
  else
    printf 'FAIL [%s] (parser=%s): expected exit 2 + BLOCKED, got exit %s: %s\n' "$name" "$parser" "$rc" "$msg" >&2
    fail=$((fail + 1))
  fi
}

expect_allow() {
  local name=$1 payload=$2 parser=${3:-auto}
  local out rc msg
  out=$(run_guard "$parser" "$payload")
  rc=${out%%$'\n'*}
  msg=${out#*$'\n'}
  if [[ $rc == 0 ]]; then
    pass=$((pass + 1))
  else
    printf 'FAIL [%s] (parser=%s): expected exit 0, got exit %s: %s\n' "$name" "$parser" "$rc" "$msg" >&2
    fail=$((fail + 1))
  fi
}

bash_payload() {
  jq -cn --arg cmd "$1" '{tool_name: "Bash", tool_input: {command: $cmd}}'
}
read_payload() {
  jq -cn --arg fp "$1" '{tool_name: "Read", tool_input: {file_path: $fp}}'
}
write_payload() {
  jq -cn --arg fp "$1" --arg c "$2" '{tool_name: "Write", tool_input: {file_path: $fp, content: $c}}'
}

# 1. Dangerous git commands
expect_block "force push --force" "$(bash_payload 'git push --force origin feat/demo')"
expect_block "force push -f" "$(bash_payload 'git push -f origin feat/demo')"
expect_block "force push lease" "$(bash_payload 'git push --force-with-lease origin feat/demo')"
expect_block "force push lease=ref" "$(bash_payload 'git push --force-with-lease=feat origin feat/demo')"
expect_block "force push +refspec" "$(bash_payload 'git push origin +feat/demo:feat/demo')"
expect_block "direct push main" "$(bash_payload 'git push origin main')"
expect_block "direct push feat:main" "$(bash_payload 'git push origin feat/x:main')"
expect_block "direct push HEAD:refs/heads/main" "$(bash_payload 'git push origin HEAD:refs/heads/main')"
expect_block "delete remote main (:main)" "$(bash_payload 'git push origin :main')"
expect_block "direct push HEAD:master" "$(bash_payload 'git push origin HEAD:master')"
expect_block "reset --hard" "$(bash_payload 'git reset --hard HEAD~1')"
expect_block "clean -fdx" "$(bash_payload 'git clean -fdx')"
expect_block "checkout -- ." "$(bash_payload 'git checkout -- .')"
expect_block "checkout ." "$(bash_payload 'git checkout .')"
expect_block "restore ." "$(bash_payload 'git restore .')"
expect_block "commit --no-verify" "$(bash_payload 'git commit --no-verify -m wip')"
expect_block "branch -D main" "$(bash_payload 'git branch -D main')"
expect_block "quoted push main" "$(bash_payload 'git push origin "main"')"
expect_block "single-quoted push main" "$(bash_payload "git push origin 'main'")"
expect_block "quoted +refspec" "$(bash_payload 'git push origin "+feat:feat"')"
expect_block "quoted --force" "$(bash_payload 'git push "--force" origin feat')"
expect_block "quoted reset --hard" "$(bash_payload 'git reset "--hard"')"
expect_block "quoted checkout ." "$(bash_payload 'git checkout "."')"
expect_block "quoted branch -D main" "$(bash_payload 'git branch -D "main"')"

# Safe git & compound .NET commands (regression tests against false positives)
expect_allow "empty command" "$(bash_payload '')"
expect_allow "bare git branch" "$(bash_payload 'git branch')"
expect_allow "git status" "$(bash_payload 'git status -s')"
expect_allow "push feature branch" "$(bash_payload 'git push -u origin feat/add-export')"
expect_allow "git diff" "$(bash_payload 'git diff origin/main...HEAD')"
expect_allow "dotnet -f then feature push" "$(bash_payload 'dotnet build -f net8.0 && git push -u origin feat/x')"
expect_allow "feature push then checkout main" "$(bash_payload 'git push -u origin feat/x && git checkout main')"
expect_allow "commit msg mentioning push main" "$(bash_payload 'git commit -m "fix: push main branch"')"
expect_allow "commit msg exact --no-verify" "$(bash_payload 'git commit -m "--no-verify"')"
expect_allow "commit msg mentioning --no-verify" "$(bash_payload 'git commit -m "docs: mention --no-verify"')"
expect_allow "commit msg mentioning reset --hard" "$(bash_payload 'git commit -m "fix: reset --hard bug"')"

# 2. Destructive deletes (POSIX + Windows PowerShell/CMD)
expect_block "rm -rf /" "$(bash_payload 'rm -rf /')"
expect_block "rm -rf ~" "$(bash_payload 'rm -rf ~')"
expect_block "rm -rf ." "$(bash_payload 'rm -rf .')"
expect_block "rm -rf C:\\" "$(bash_payload "rm -rf C:\\")"
expect_block "Remove-Item C:\\" "$(bash_payload "Remove-Item -Recurse -Force C:\\")"
expect_block "rd /s /q C:\\" "$(bash_payload "rd /s /q C:\\")"

# Safe scoped deletes (including compound with dotnet build .)
expect_allow "rm -rf build output" "$(bash_payload 'rm -rf ./bin/Debug')"
expect_allow "rm -rf ./bin && dotnet build ." "$(bash_payload 'rm -rf ./bin && dotnet build .')"
expect_allow "rm -rf obj && dotnet publish ." "$(bash_payload 'rm -rf obj && dotnet publish -c Release .')"
expect_allow "Remove-Item ./bin && dotnet build ." "$(bash_payload 'Remove-Item -Recurse ./bin && dotnet build .')"
expect_allow "Remove-Item publish dir" "$(bash_payload 'Remove-Item -Recurse -Force .\publish')"

# 3. Credential reads (Unix + Windows paths, CRLF, redirections, Grep)
expect_block "Read .env" "$(read_payload '.env')"
expect_block "Read .env.production" "$(read_payload '/repo/.env.production')"
expect_block "Read Windows appsettings.Secrets.json" "$(read_payload 'C:\Users\dev\repo\appsettings.Secrets.json')"
expect_block "Read Windows .pfx cert" "$(read_payload 'C:\certs\signing.pfx')"
# shellcheck disable=SC2088 # intentional literal tilde path payload
expect_block "Read ssh key" "$(read_payload '~/.ssh/id_ed25519')"
expect_block "Grep .env" "$(jq -cn '{tool_name: "Grep", tool_input: {pattern: "KEY", path: ".env"}}')"
expect_block "Bash cat .env" "$(bash_payload 'cat .env')"
expect_block "Bash cat <secrets.json" "$(bash_payload 'cat <secrets.json')"
expect_block "Bash cat secrets.json|head" "$(bash_payload 'cat secrets.json|head')"
expect_block "Bash Get-Content secrets.json" "$(bash_payload 'Get-Content C:\repo\secrets.json')"
expect_block "Bash CRLF Get-Content secrets.json" "$(jq -cn '{tool_name: "Bash", tool_input: {command: "Get-Content C:\\repo\\secrets.json\r\n"}}')"

# Safe template reads
expect_allow "Read .env.example" "$(read_payload '.env.example')"
expect_allow "Read Windows .env.template" "$(read_payload 'C:\repo\.env.template')"
expect_allow "Read appsettings.Development.json" "$(read_payload 'C:\repo\appsettings.Development.json')"

# 4. Secret writes (build synthetic tokens at runtime so scrub-check stays clean)
fake_pem="-----BEGIN RSA ""PRIVATE KEY-----"
fake_aws="AKIA""0123456789ABCDEF"
fake_gh="ghp_""0123456789abcdef0123456789abcdef0123"
fake_conn="Server=sql.internal;Database=App;User Id=svc;Password=SuperRealProdPass99!;"
placeholder_conn="Server=localhost;Database=App;User Id=dev;Password=YOUR_PASSWORD_HERE;"
mixed_conn=$(printf '// %s\n%s' "$placeholder_conn" "$fake_conn")

expect_block "Write private key" "$(write_payload 'src/config.cs' "$fake_pem")"
expect_block "Write AWS key" "$(write_payload 'src/config.cs' "key=$fake_aws")"
expect_block "Write GitHub token" "$(write_payload 'src/config.cs' "token=$fake_gh")"
expect_block "Write SQL password" "$(write_payload 'appsettings.json' "$fake_conn")"
expect_block "Write mixed placeholder + real password" "$(write_payload 'appsettings.json' "$mixed_conn")"
expect_block "Write directly to .env" "$(write_payload '.env' 'PORT=5000')"
expect_block "Write Windows appsettings.Secrets.json" "$(write_payload 'C:\repo\appsettings.Secrets.json' '{}')"
expect_block "MultiEdit with secret" "$(jq -cn --arg s "$fake_aws" '{tool_name:"MultiEdit",tool_input:{file_path:"src/a.cs",edits:[{old_string:"a",new_string:$s}]}}')"

expect_allow "Write placeholder conn string" "$(write_payload 'appsettings.json' "$placeholder_conn")"
expect_allow "Write .env.example" "$(write_payload '.env.example' 'PORT=5000')"

# 5. Multi-parser backends + fail-closed checks
for parser in jq node python; do
  expect_block "parser=$parser blocks force push" "$(bash_payload 'git push --force origin feat')" "$parser"
  expect_block "parser=$parser blocks secret write" "$(write_payload 'a.txt' "$fake_aws")" "$parser"
  expect_allow "parser=$parser allows git status" "$(bash_payload 'git status')" "$parser"
done

expect_block "fail-closed when no parser" "$(bash_payload 'git status')" "none"
expect_block "fail-closed on empty payload" "" "auto"
expect_block "fail-closed on malformed JSON" "{not-json" "auto"
expect_block "fail-closed on array JSON" '[]' "auto"
expect_block "fail-closed on wrong-typed command" '{"tool_name":"Bash","tool_input":{"command":123}}' "auto"

# 6. Windows-specific regressions: backslash git.exe, WindowsApps python3 stub, and CRLF PowerShell output
expect_block "Windows quoted backslash git.exe force push" "$(bash_payload '"C:\Program Files\Git\cmd\git.exe" push --force origin main')"
expect_block "Windows unquoted backslash git.exe force push" "$(bash_payload 'C:\Git\cmd\git.exe push --force origin main')"

win_tmp=$(mktemp -d "${TMPDIR:-/tmp}/practice-lite-win.XXXXXX")
trap 'rm -rf -- "$win_tmp"' EXIT
mkdir -p "$win_tmp/Microsoft/WindowsApps" "$win_tmp/bin"
for tool in cat base64 tr bash env; do
  tool_path=$(command -v "$tool")
  ln -s "$tool_path" "$win_tmp/bin/$tool"
done
# Stub Microsoft Store python3 alias that fails like WindowsApps 0-byte alias and records if executed
printf '#!/usr/bin/env bash\nprintf ran >"%s/stub-ran"\nexit 126\n' "$win_tmp" >"$win_tmp/Microsoft/WindowsApps/python3"
chmod +x "$win_tmp/Microsoft/WindowsApps/python3"
# Stub powershell.exe that emits valid base64 lines with Windows CRLF endings
cat >"$win_tmp/bin/powershell.exe" <<'PS_STUB'
#!/usr/bin/env bash
raw=$(cat)
if [[ $raw == *"--force"* ]]; then
  printf 'QmFzaA==\r\nZ2l0IHB1c2ggLS1mb3JjZSBvcmlnaW4gbWFpbg==\r\n\r\n\r\n'
else
  printf 'QmFzaA==\r\nZ2l0IHN0YXR1cw==\r\n\r\n\r\n'
fi
PS_STUB
chmod +x "$win_tmp/bin/powershell.exe"

win_path="$win_tmp/Microsoft/WindowsApps:$win_tmp/bin"
set +e
out=$(printf '%s' "$(bash_payload 'git status')" | PATH="$win_path" GUARD_JSON_PARSER=auto bash "$GUARD" 2>&1)
rc=$?
set -e
if ((rc == 0)); then
  pass=$((pass + 1))
else
  echo "FAIL [WindowsApps python3 stub + CRLF powershell allow]: expected exit 0, got $rc ($out)" >&2
  fail=$((fail + 1))
fi

set +e
out=$(printf '%s' "$(bash_payload 'git push --force origin main')" | PATH="$win_path" GUARD_JSON_PARSER=auto bash "$GUARD" 2>&1)
rc=$?
set -e
if ((rc == 2)) && [[ $out == *"BLOCKED [dangerous git]"* ]]; then
  pass=$((pass + 1))
else
  echo "FAIL [WindowsApps python3 stub + CRLF powershell block]: expected exit 2 + BLOCKED [dangerous git], got $rc ($out)" >&2
  fail=$((fail + 1))
fi

set +e
out=$(printf '%s' "$(bash_payload 'git status')" | PATH="$win_path" GUARD_JSON_PARSER=python bash "$GUARD" 2>&1)
rc=$?
set -e
if ((rc == 2)) && [[ $out == *"BLOCKED [parser]"* ]]; then
  pass=$((pass + 1))
else
  echo "FAIL [GUARD_JSON_PARSER=python skips WindowsApps stub]: expected exit 2 + BLOCKED [parser], got $rc ($out)" >&2
  fail=$((fail + 1))
fi

if [[ ! -e $win_tmp/stub-ran ]]; then
  pass=$((pass + 1))
else
  echo "FAIL [WindowsApps stub must never be executed]: sentinel $win_tmp/stub-ran was created" >&2
  fail=$((fail + 1))
fi

# Regression check (#537): starter/practice-lite/ is copied directly into target repo roots,
# so it must never contain a README.md that would overwrite the target project's README.md.
if [[ ! -e $ROOT/starter/practice-lite/README.md ]]; then
  pass=$((pass + 1))
else
  echo "FAIL [starter/practice-lite payload hygiene]: starter/practice-lite/README.md must not exist (keep docs in starter/README.md)" >&2
  fail=$((fail + 1))
fi

if ((fail > 0)); then
  printf 'practice-lite-guard.test.sh: %d passed, %d failed\n' "$pass" "$fail" >&2
  exit 1
fi
printf 'ok    practice-lite-guard.sh (%d cases passed across jq, node, python, powershell/CRLF, and fail-closed)\n' "$pass"
