#!/usr/bin/env bash
# Komputa Practice Lite — cross-platform PreToolUse safety guard.
# Works under Windows Git Bash (+ built-in PowerShell), macOS (Bash 3.2+),
# and Linux with zero external dependencies (jq -> node -> python -> powershell).
#
# Fail-closed: malformed JSON, missing JSON parser, decode failure, or any
# unexpected internal error exits 2 with a BLOCKED message on stderr.
set -uo pipefail

# shellcheck disable=SC2329 # invoked by EXIT trap
on_exit() {
  local rc=$?
  if ((rc != 0 && rc != 2)); then
    printf 'BLOCKED [guard internal error]: guard exited %d; refusing action (fail-closed).\n' "$rc" >&2
    exit 2
  fi
}
trap on_exit EXIT

block() {
  printf 'BLOCKED [%s]: %s\n' "$1" "$2" >&2
  exit 2
}

lower_str() {
  printf '%s' "$1" | tr '[:upper:]' '[:lower:]'
}

decode_b64() {
  local v=$1 out rc=0
  if [[ -z $v ]]; then
    return 0
  fi
  out=$(printf '%s' "$v" | base64 -d 2>/dev/null) || rc=$?
  if ((rc != 0)); then
    rc=0
    out=$(printf '%s' "$v" | base64 -D 2>/dev/null) || rc=$?
  fi
  if ((rc != 0)); then
    return 1
  fi
  printf '%s' "$out"
}

# Extracts 4 base64-encoded lines: tool_name, command, target_path, written_text.
# target_path combines file_path (Read/Write/Edit) or path (Grep).
# Fails non-zero if stdin is not a single JSON object or fields have wrong types.
parse_with_jq() {
  # shellcheck disable=SC2016 # jq variables
  jq -s -r '
    def must_str(k):
      if has(k) and (.[k] != null) then
        (if (.[k] | type) == "string" then .[k] else error("wrong type: " + k) end)
      else "" end;
    if length == 1 and (.[0] | type) == "object" then .[0] else error("not one object") end
    | . as $p
    | (if has("tool_name") and (.tool_name != null) and ((.tool_name | type) != "string") then error("bad tool_name") else . end)
    | ($p.tool_name // "") as $tn
    | ($p.tool_input // {}) as $ti
    | if ($ti | type) != "object" then error("tool_input not object") else . end
    | ($ti | must_str("command")) as $cmd
    | (($ti | must_str("file_path")) | if length > 0 then . else ($ti | must_str("path")) end) as $fp
    | ([ ($ti | must_str("content")),
         ($ti | must_str("new_string")),
         (if ($ti | has("edits")) and ($ti.edits != null) then
            if ($ti.edits | type) == "array" then
              $ti.edits[] | if type == "object" then must_str("new_string") else error("bad edit") end
            else error("edits not array") end
          else empty end) ] | join("\n")) as $txt
    | ($tn | @base64), ($cmd | @base64), ($fp | @base64), ($txt | @base64)
  ' 2>/dev/null
}

parse_with_node() {
  node -e '
    const fs = require("node:fs");
    const raw = fs.readFileSync(0, "utf8");
    const p = JSON.parse(raw);
    if (!p || typeof p !== "object" || Array.isArray(p)) process.exit(1);
    const mustStr = (o, k) => {
      if (!(k in o) || o[k] === null || o[k] === undefined) return "";
      if (typeof o[k] !== "string") process.exit(1);
      return o[k];
    };
    const tn = mustStr(p, "tool_name");
    const ti = p.tool_input === undefined || p.tool_input === null ? {} : p.tool_input;
    if (typeof ti !== "object" || Array.isArray(ti)) process.exit(1);
    const cmd = mustStr(ti, "command");
    const fp = mustStr(ti, "file_path") || mustStr(ti, "path");
    const parts = [mustStr(ti, "content"), mustStr(ti, "new_string")];
    if ("edits" in ti && ti.edits !== null && ti.edits !== undefined) {
      if (!Array.isArray(ti.edits)) process.exit(1);
      for (const e of ti.edits) {
        if (!e || typeof e !== "object" || Array.isArray(e)) process.exit(1);
        parts.push(mustStr(e, "new_string"));
      }
    }
    const b64 = (s) => Buffer.from(s, "utf8").toString("base64");
    process.stdout.write([tn, cmd, fp, parts.join("\n")].map(b64).join("\n") + "\n");
  ' 2>/dev/null
}

parse_with_python() {
  local py=$1
  "$py" -c '
import base64, json, sys
p = json.loads(sys.stdin.read())
if not isinstance(p, dict):
    sys.exit(1)
def must_str(o, k):
    v = o.get(k)
    if v is None:
        return ""
    if not isinstance(v, str):
        sys.exit(1)
    return v
tn = must_str(p, "tool_name")
ti = p.get("tool_input")
if ti is None:
    ti = {}
if not isinstance(ti, dict):
    sys.exit(1)
cmd = must_str(ti, "command")
fp = must_str(ti, "file_path") or must_str(ti, "path")
parts = [must_str(ti, "content"), must_str(ti, "new_string")]
edits = ti.get("edits")
if edits is not None:
    if not isinstance(edits, list):
        sys.exit(1)
    for e in edits:
        if not isinstance(e, dict):
            sys.exit(1)
        parts.append(must_str(e, "new_string"))
for s in (tn, cmd, fp, "\n".join(parts)):
    print(base64.b64encode(s.encode("utf-8")).decode("ascii"))
' 2>/dev/null
}

parse_with_powershell() {
  local ps=$1
  # shellcheck disable=SC2016 # PowerShell script variables
  "$ps" -NoProfile -NonInteractive -Command '
    $ErrorActionPreference = "Stop"
    $sr = New-Object System.IO.StreamReader([Console]::OpenStandardInput(), [Text.Encoding]::UTF8)
    $raw = $sr.ReadToEnd()
    if (-not $raw.TrimStart().StartsWith("{")) { exit 1 }
    $p = $raw | ConvertFrom-Json
    if ($null -eq $p -or $p -is [System.Array] -or $p -is [string] -or $p -is [ValueType]) { exit 1 }
    function MustStr($obj, $key) {
      $prop = $obj.PSObject.Properties[$key]
      if ($null -eq $prop -or $null -eq $prop.Value) { return "" }
      if ($prop.Value -isnot [string]) { exit 1 }
      return $prop.Value
    }
    $tn = MustStr $p "tool_name"
    $tiProp = $p.PSObject.Properties["tool_input"]
    $ti = if ($null -eq $tiProp -or $null -eq $tiProp.Value) { [pscustomobject]@{} } else { $tiProp.Value }
    if ($ti -is [System.Array] -or $ti -is [string] -or $ti -is [ValueType]) { exit 1 }
    $cmd = MustStr $ti "command"
    $fp = MustStr $ti "file_path"
    if ([string]::IsNullOrEmpty($fp)) { $fp = MustStr $ti "path" }
    $parts = @((MustStr $ti "content"), (MustStr $ti "new_string"))
    $editsProp = $ti.PSObject.Properties["edits"]
    if ($null -ne $editsProp -and $null -ne $editsProp.Value) {
      if ($editsProp.Value -isnot [System.Array]) { exit 1 }
      foreach ($e in $editsProp.Value) {
        if ($null -eq $e -or $e -is [System.Array] -or $e -is [string] -or $e -is [ValueType]) { exit 1 }
        $parts += (MustStr $e "new_string")
      }
    }
    function B64($s) { [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($s)) }
    Write-Output (B64 $tn)
    Write-Output (B64 $cmd)
    Write-Output (B64 $fp)
    Write-Output (B64 ($parts -join "`n"))
  ' 2>/dev/null
}

is_usable_python() {
  local py=$1 resolved lower
  resolved=$(command -v "$py" 2>/dev/null) || return 1
  lower=$(lower_str "$resolved")
  # Skip 0-byte Microsoft Store App Execution Alias stubs on Windows 10/11
  case $lower in
    */microsoft/windowsapps/* | *\\microsoft\\windowsapps\\*) return 1 ;;
  esac
  "$resolved" -c "import sys" </dev/null >/dev/null 2>&1
}

extract_fields() {
  local preferred=${GUARD_JSON_PARSER:-auto}
  case $preferred in
    jq) parse_with_jq ;;
    node) parse_with_node ;;
    python)
      if is_usable_python python3; then
        parse_with_python python3
      elif is_usable_python python; then
        parse_with_python python
      else
        return 127
      fi
      ;;
    powershell)
      if command -v powershell.exe >/dev/null 2>&1; then
        parse_with_powershell powershell.exe
      else
        parse_with_powershell pwsh
      fi
      ;;
    none) return 127 ;;
    auto)
      if command -v jq >/dev/null 2>&1; then
        parse_with_jq
      elif command -v node >/dev/null 2>&1; then
        parse_with_node
      elif is_usable_python python3; then
        parse_with_python python3
      elif is_usable_python python; then
        parse_with_python python
      elif command -v powershell.exe >/dev/null 2>&1; then
        parse_with_powershell powershell.exe
      elif command -v pwsh >/dev/null 2>&1; then
        parse_with_powershell pwsh
      else
        return 127
      fi
      ;;
    *) return 127 ;;
  esac
}

raw_payload=$(cat)
if [[ -z ${raw_payload//[[:space:]]/} ]]; then
  block "payload" "empty hook payload received; refusing action (fail-closed)."
fi

parsed=$(printf '%s' "$raw_payload" | extract_fields)
parse_rc=$?
if ((parse_rc == 127)); then
  block "parser" "no JSON parser (jq, node, python, or powershell) found on PATH."
elif ((parse_rc != 0)); then
  block "payload" "malformed hook payload or wrong field types; refusing action (fail-closed)."
fi

cr=$'\r'
b64_lines=()
while IFS= read -r line; do
  b64_lines+=("${line%"$cr"}")
done <<<"$parsed"

if ((${#b64_lines[@]} < 4)); then
  block "payload" "incomplete hook payload received; refusing action (fail-closed)."
fi

tool_name=$(decode_b64 "${b64_lines[0]}") || block "payload" "base64 decode failed for tool_name (fail-closed)."
command_text=$(decode_b64 "${b64_lines[1]}") || block "payload" "base64 decode failed for command (fail-closed)."
file_path=$(decode_b64 "${b64_lines[2]}") || block "payload" "base64 decode failed for file_path (fail-closed)."
written_text=$(decode_b64 "${b64_lines[3]}") || block "payload" "base64 decode failed for content (fail-closed)."

# Normalize path slashes and lowercase for cross-platform matching.
norm_path() {
  local p=$1
  p=${p//$'\r'/}
  p=${p//\\//}
  lower_str "$p"
}

is_safe_template_file() {
  local lower=$1
  local re_tpl='\.(example|sample|template|dist)$'
  [[ $lower =~ $re_tpl ]]
}

is_sensitive_path() {
  local lower base
  lower=$(norm_path "$1")
  [[ -n $lower ]] || return 1
  if is_safe_template_file "$lower"; then
    return 1
  fi
  base=${lower##*/}
  case $base in
    .env | .env.* | appsettings.secrets.json | secrets.json | local.settings.json | credentials.json | .netrc | _netrc | id_rsa | id_ed25519 | id_ecdsa | id_dsa | *.pfx | *.p12 | *.pem | *.key)
      return 0
      ;;
  esac
  case $lower in
    */.aws/credentials | */.azure/accesstokens.json | */.azure/msal_token_cache* | */.config/gh/hosts.yml | */.kube/config)
      return 0
      ;;
  esac
  return 1
}

# Splits a shell command into individual simple-command segments on ;, &&, ||, |, \n
# outside single/double quotes, storing them in global SEGMENTS.
split_segments() {
  local s=${1//$'\r'/}
  local len=${#s} i=0 ch next q="" cur=""
  SEGMENTS=()
  while ((i < len)); do
    ch=${s:i:1}
    if [[ -n $q ]]; then
      if [[ $ch == "\\" && $q == '"' && $((i + 1)) -lt $len ]]; then
        cur+="$ch${s:i+1:1}"
        i=$((i + 2))
        continue
      fi
      cur+="$ch"
      if [[ $ch == "$q" ]]; then
        q=""
      fi
      i=$((i + 1))
      continue
    fi
    if [[ $ch == "'" || $ch == '"' ]]; then
      q=$ch
      cur+="$ch"
      i=$((i + 1))
      continue
    fi
    if [[ $ch == ';' || $ch == $'\n' || $ch == '|' ]]; then
      SEGMENTS+=("$cur")
      cur=""
      next=${s:i+1:1}
      if [[ $ch == '|' && $next == '|' ]]; then
        i=$((i + 2))
      else
        i=$((i + 1))
      fi
      continue
    fi
    if [[ $ch == '&' ]]; then
      next=${s:i+1:1}
      if [[ $next == '&' ]]; then
        SEGMENTS+=("$cur")
        cur=""
        i=$((i + 2))
        continue
      fi
    fi
    cur+="$ch"
    i=$((i + 1))
  done
  if [[ -n $cur ]]; then
    SEGMENTS+=("$cur")
  fi
}

# Quote-aware shell tokenizer storing unquoted tokens into global TOKS.
# Preserves quoted argument contents (so `git push origin "main"` produces
# token `main`, while `-m "fix: push main"` stays a single argument token).
tokenize_segment() {
  local s=$1
  local len=${#s} i=0 ch q="" cur="" in_tok=0
  TOKS=()
  while ((i < len)); do
    ch=${s:i:1}
    if [[ -n $q ]]; then
      if [[ $ch == "\\" && $q == '"' && $((i + 1)) -lt $len ]]; then
        local esc=${s:i+1:1}
        if [[ $esc == '"' || $esc == "\\" || $esc == '$' || $esc == '`' ]]; then
          cur+="$esc"
          i=$((i + 2))
          continue
        fi
      fi
      if [[ $ch == "$q" ]]; then
        q=""
      else
        cur+="$ch"
      fi
      i=$((i + 1))
      continue
    fi
    if [[ $ch == "'" || $ch == '"' ]]; then
      q=$ch
      in_tok=1
      i=$((i + 1))
      continue
    fi
    if [[ $ch == " " || $ch == $'\t' || $ch == $'\n' ]]; then
      if ((in_tok)); then
        TOKS+=("$cur")
        cur=""
        in_tok=0
      fi
      i=$((i + 1))
      continue
    fi
    cur+="$ch"
    in_tok=1
    i=$((i + 1))
  done
  if ((in_tok)); then
    TOKS+=("$cur")
  fi
}

check_git_segment() {
  local seg=$1
  tokenize_segment "$seg"
  ((${#TOKS[@]} >= 2)) || return 0

  # Skip leading env assignments (FOO=bar) or `env`
  local idx=0
  while ((idx < ${#TOKS[@]})); do
    if [[ ${TOKS[$idx]} == *=* || ${TOKS[$idx]} == "env" ]]; then
      idx=$((idx + 1))
    else
      break
    fi
  done
  ((idx < ${#TOKS[@]})) || return 0

  local cmd_name
  cmd_name=$(lower_str "${TOKS[$idx]}")
  cmd_name=${cmd_name##*/}
  cmd_name=${cmd_name##*\\}
  [[ $cmd_name == "git" || $cmd_name == "git.exe" ]] || return 0
  idx=$((idx + 1))

  # Skip known git global options before the subcommand
  while ((idx < ${#TOKS[@]})); do
    case ${TOKS[$idx]} in
      -C | -c | --git-dir | --work-tree | --namespace | --config-env)
        idx=$((idx + 2))
        ;;
      --git-dir=* | --work-tree=* | --no-pager | -p | --paginate | --bare | --no-replace-objects | --literal-pathspecs)
        idx=$((idx + 1))
        ;;
      *)
        break
        ;;
    esac
  done
  ((idx < ${#TOKS[@]})) || return 0

  local sub=${TOKS[$idx]}
  local -a args=()
  if ((idx + 1 < ${#TOKS[@]})); then
    args=("${TOKS[@]:idx+1}")
  fi
  local arg prev_flag=""
  local -a positionals=()

  case $sub in
    push)
      local re_plus='^\+[^[:space:]]+'
      local re_main_target='^(main|master|refs/heads/main|refs/heads/master)$'
      local re_colon_main=':(main|master|refs/heads/main|refs/heads/master)$'
      for arg in ${args[@]+"${args[@]}"}; do
        if [[ -n $prev_flag ]]; then
          prev_flag=""
          continue
        fi
        case $arg in
          --force | -f | --force-with-lease | --force-with-lease=* | --force-if-includes)
            block "dangerous git" "force-pushing rewrites shared history. Push a normal commit or ask the engineer to run it manually."
            ;;
          --no-verify)
            block "dangerous git" "never bypass git hooks with --no-verify. Fix the failing check instead."
            ;;
          -o | --push-option | --receive-pack | --exec | --repo)
            prev_flag=$arg
            ;;
          -*) ;;
          *)
            if [[ $arg =~ $re_plus ]]; then
              block "dangerous git" "force-pushing (+refspec) rewrites shared history. Push a normal commit or ask the engineer to run it manually."
            fi
            if [[ $arg =~ $re_main_target ]] || [[ $arg =~ $re_colon_main ]]; then
              block "dangerous git" "do not push or delete main/master directly. Push a feature branch and open a pull request."
            fi
            positionals+=("$arg")
            ;;
        esac
      done
      # Bare `git push` or `git push <remote>` (no explicit refspec) while on main/master
      if ((${#positionals[@]} <= 1)); then
        local cur_branch
        cur_branch=$(git symbolic-ref --short HEAD 2>/dev/null || true)
        if [[ $cur_branch == main || $cur_branch == master ]]; then
          block "dangerous git" "currently on '$cur_branch'; do not push directly to $cur_branch. Switch to a feature branch first."
        fi
      fi
      ;;
    reset)
      for arg in ${args[@]+"${args[@]}"}; do
        if [[ $arg == "--hard" ]]; then
          block "dangerous git" "'git reset --hard' discards uncommitted work. Stash or create a backup branch instead."
        fi
      done
      ;;
    clean)
      local re_clean_f='^-[A-Za-z]*f'
      for arg in ${args[@]+"${args[@]}"}; do
        if [[ $arg == "--force" ]] || [[ $arg =~ $re_clean_f ]]; then
          block "dangerous git" "'git clean -f' permanently deletes untracked files. Inspect with 'git clean -nd' first."
        fi
      done
      ;;
    checkout)
      for arg in ${args[@]+"${args[@]}"}; do
        if [[ $arg == "." ]]; then
          block "dangerous git" "discarding all working tree changes ('git checkout .') is blocked. Revert specific files deliberately instead."
        fi
      done
      ;;
    restore)
      for arg in ${args[@]+"${args[@]}"}; do
        if [[ $arg == "." ]]; then
          block "dangerous git" "discarding all working tree changes ('git restore .') is blocked. Revert specific files deliberately instead."
        fi
      done
      ;;
    commit)
      for arg in ${args[@]+"${args[@]}"}; do
        if [[ -n $prev_flag ]]; then
          prev_flag=""
          continue
        fi
        case $arg in
          -m | --message | -F | --file | -C | --reuse-message | -c | --reedit-message | --author | --date)
            prev_flag=$arg
            ;;
          --no-verify | -n)
            block "dangerous git" "never bypass git hooks with --no-verify. Fix the failing check instead."
            ;;
        esac
      done
      ;;
    branch)
      local has_force_del=0
      for arg in ${args[@]+"${args[@]}"}; do
        if [[ $arg == "-D" || $arg == "--delete" ]]; then
          has_force_del=1
        elif ((has_force_del)) && [[ $arg == "main" || $arg == "master" ]]; then
          block "dangerous git" "deleting main/master branch is blocked."
        fi
      done
      ;;
  esac
}

check_delete_segment() {
  local seg=$1
  local lower
  lower=$(lower_str "$seg")
  local re_rm='^[[:space:]]*rm[[:space:]]+.*(-[a-z]*r[a-z]*f|-[a-z]*f[a-z]*r|--recursive)'
  # shellcheck disable=SC2016 # literal $home pattern inside regex
  local re_rm_root='[[:space:]](/|/\*|~|~/\*|\$home|\$\{home\}|\.|/\.\.|\.\.|c:|c:/|c:\\|/c|/c/)([[:space:]"'\''\\]|$)'
  local re_ps='^[[:space:]]*(remove-item|ri|rd|rmdir)[[:space:]]+.*(-recurse|/s)'
  # shellcheck disable=SC2016 # literal $home pattern inside regex
  local re_ps_root='[[:space:]"'\''](/|~|\$home|%userprofile%|\.\.|\.|[a-z]:\\|[a-z]:/)([[:space:]"'\'']|$)'

  if [[ $lower =~ $re_rm ]] && [[ $lower =~ $re_rm_root ]]; then
    block "destructive delete" "recursive forced delete of root, home, drive, or working directory is blocked."
  fi

  if [[ $lower =~ $re_ps ]] && [[ $lower =~ $re_ps_root ]]; then
    block "destructive delete" "recursive deletion of root, home, drive, or working directory is blocked."
  fi
}

check_cred_read_segment() {
  local seg=$1
  local lower
  lower=$(lower_str "$seg")
  local re_read='^[[:space:]]*(cat|type|get-content|gc|head|tail|less|more|grep|select-string|base64|certutil)([[:space:]<]|$)'
  [[ $lower =~ $re_read ]] || return 0

  # Separate redirection operators (<, >) so `cat <secrets.json` is tokenized cleanly
  local spaced=${seg//</ }
  spaced=${spaced//>/ }
  local -a toks=()
  set -f
  # shellcheck disable=SC2206 # intentional word splitting with set -f
  toks=($spaced)
  set +f

  local tok cleaned
  for tok in ${toks[@]+"${toks[@]}"}; do
    cleaned=${tok#\"}
    cleaned=${cleaned%\"}
    cleaned=${cleaned#\'}
    cleaned=${cleaned%\'}
    if is_sensitive_path "$cleaned"; then
      block "credential read" "reading sensitive file '$cleaned' is blocked. Use environment variables or a secret store at runtime."
    fi
  done
}

check_secret_content() {
  local text=$1
  [[ -n $text ]] || return 0
  local patterns=(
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
    "xox[baprs]-[A-Za-z0-9-]{10,}"
  )
  local pat
  for pat in "${patterns[@]}"; do
    if printf '%s\n' "$text" | grep -E -q -- "$pat"; then
      block "secret write" "content matches secret pattern '$pat'. Never write real credentials or keys into files."
    fi
  done

  # Connection-string credentials: strip obvious placeholder tokens per occurrence
  # before checking so a placeholder on one line cannot mask a real secret on another.
  local sanitized
  sanitized=$(printf '%s\n' "$text" | sed -E \
    -e 's/([Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Ww][Dd]|[Aa][Cc][Cc][Oo][Uu][Nn][Tt][Kk][Ee][Yy]|[Ss][Hh][Aa][Rr][Ee][Dd][Aa][Cc][Cc][Ee][Ss][Ss][Kk][Ee][Yy])=([Yy][Oo][Uu][Rr][-_]|[Rr][Ee][Pp][Ll][Aa][Cc][Ee][-_]|[Pp][Ll][Aa][Cc][Ee][Hh][Oo][Ll][Dd][Ee][Rr]|[Cc][Hh][Aa][Nn][Gg][Ee][Mm][Ee]|[Ee][Xx][Aa][Mm][Pp][Ll][Ee])[^;"'\''[:space:]]*/\1=<redacted-placeholder>/g')
  local conn_re='(Password|Pwd|AccountKey|SharedAccessKey)=[^;<$%\{\}"'\''[:space:]]{8,}'
  if printf '%s\n' "$sanitized" | grep -E -q -- "$conn_re"; then
    block "secret write" "content contains a real connection-string password or key. Use user-secrets, env vars, or a secret store."
  fi
}

case $tool_name in
  Bash)
    split_segments "$command_text"
    for seg in ${SEGMENTS[@]+"${SEGMENTS[@]}"}; do
      check_git_segment "$seg"
      check_delete_segment "$seg"
      check_cred_read_segment "$seg"
    done
    ;;
  Read | Grep)
    if is_sensitive_path "$file_path"; then
      block "credential read" "reading sensitive file '$file_path' is blocked. Use environment variables or a secret store at runtime."
    fi
    ;;
  Write | Edit | MultiEdit)
    if is_sensitive_path "$file_path"; then
      block "secret write" "writing directly to sensitive file '$file_path' is blocked. Commit only .env.example or placeholder templates."
    fi
    check_secret_content "$written_text"
    ;;
esac

exit 0
