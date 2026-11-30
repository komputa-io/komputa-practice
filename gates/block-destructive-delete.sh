#!/bin/bash
# A Claude Code (and Codex) PreToolUse gate for Bash. It refuses deletes that
# cannot be undone. Under the working rules (rules/working-rules.md), an
# action that cannot be undone is the lead's or the operator's decision, not a
# worker's, so the operator must run it by hand. Only a deny reaches the agent
# before the call runs, so the gate refuses (exit 2, one line on stderr); it
# never only warns.
#
# Blocks:
#  - Forge and wiki deletes: `gh repo delete`, `glab repo delete`,
#    `tea repo(s) delete|rm`, `docmost delete-space`; an API DELETE of a
#    project, group, repo, org or space (`odev api`, `gh api`, `glab api`,
#    curl, wget, http/https, xh) given by -X, --request or --method, or as
#    httpie's method word; and any HTTP call to Docmost's `api/spaces/delete`.
#  - `find` with -delete or -exec/-execdir rm, `rsync --delete*` (the destination),
#    `mv <path> /dev/null` and a literal path in rmtree/os.remove/os.unlink/
#    os.rmdir inside `python -c`: each is judged as a recursive rm of that path.
#  - A recursive rm (-r, -R or --recursive, with or without -f, in any flag
#    order) whose target lies outside the current checkout and is a whole
#    checkout (a sibling repo or worktree root, or a bare repo), a path
#    directly under home, a folder that holds a checkout up to three levels
#    down, or a path under the session tmp root (<tmp>/claude-<uid>) outside
#    this session's own folder. `git rm -r` is judged the same way, from its
#    `git -C` folder.
#  - Fail closed: a recursive rm, or a find or rsync that deletes, whose target
#    holds $( or a backtick, or a variable other than $HOME ($VAR is not resolved,
#    even when set earlier in the line): write the literal path.
#  - A recursive rm of a `.git` folder or anything under one, anywhere, the
#    current checkout included: it holds the commits that were never pushed.
#  - Any rm (recursive or not) with an unquoted glob (*, ? or [...]) whose
#    pattern lies outside the current checkout and this session's own folder
#    (`rm -f /tmp/x[0-9]*` once removed a file the agent had not made). Delete
#    only files you made, each by its exact path.
#  The target is resolved first: `cd` and `pushd` earlier in the same
#  command, `env -C`, `git -C`, `~`, `~user`, `$HOME`, `${HOME}`, `..`,
#  symlinked parents (and the link itself when the path ends in `/`), {a,b}
#  lists and globs.
#
#  - A recursive delete of the current checkout's root or a folder above it
#    (short of home and `/`): `rm -rf .`, `rm -rf ..`, an absolute path, a
#    path after `cd`, a trailing slash, `find . -delete`. It holds .git.
#    `find <root> -name x -delete` passes when a name, path or regex test comes
#    before the action, cannot match .git or a file in it, and no `!`, -o,
#    group or rm operand is there; `-name '*' -delete` and `-delete -name x` do not.
#
# Allows:
#  - Other deletes strictly inside the current checkout: the git top level
#    of the payload's cwd. There is none when cwd is in no checkout, or when
#    the checkout is home or `/`.
#  - Deletes inside this session's own folder,
#    <tmp>/claude-<uid>/<transcript folder>/<session_id>/, built from the
#    payload's transcript_path and session_id (<tmp> is $CLAUDE_CODE_TMPDIR,
#    else /tmp). It holds the session's scratchpad.
#  - A glob inside the checkout or the session's own folder, a quoted glob
#    (a literal name) and an exact path anywhere.
#  - A non-recursive rm without a glob; a recursive rm of any other path (a temp folder, a
#    folder inside a sibling checkout, a deep folder under home); and a
#    symlink named without a trailing `/` (rm removes the link only).
#  - `/`, home itself, and the working folder when it is inside the checkout. Claude Code's own
#    dangerous-rm check asks a person for those even in bypass mode, so this
#    gate does not repeat it. That check does not run under Codex.
#  - git branch and worktree removals: block-dangerous-git.sh judges those.
#  - Text that only mentions a delete: heredoc bodies and quoted arguments
#    are data. A quoted argument of bash/sh -c, eval, su or watch is
#    commands, so it is judged, and so is the body of $(...) and `...`. An
#    ssh command string is judged for forge deletes only: its paths are on
#    another machine.
#
# Does not catch: a target in a {1..3} range; text piped to a shell
# (echo ... | bash); targets read by xargs; find -exec of anything but rm;
# a non-literal path in Python; other tools that delete; rm over ssh;
# a delete inside a script file or an alias; an HTTP method override header;
# a forge's web UI. A rm of a subfolder of a sibling checkout is allowed:
# git can restore its tracked files.
#
# A payload that is not one JSON object, or a Bash call with no command
# string, is refused. Any other failure inside the gate also refuses (exit 2),
# because exit 1 would let the call run.

# No -e: a failed test is a normal answer here. Every path ends in exit 0 or
# exit 2, and the trap turns any other exit into a refusal.
set -uo pipefail
# shellcheck disable=SC2329 # run by the EXIT trap
on_exit() {
  local rc=$?
  if ((rc != 0 && rc != 2)); then
    echo "BLOCKED [delete gate: internal error]: the gate failed (exit $rc), so the call is refused. Check the hook." >&2
    exit 2
  fi
}
trap on_exit EXIT
unset GIT_DIR GIT_WORK_TREE

# refuse <rule> <what>: one line naming the rule, then exit 2.
refuse() {
  local what=${2//[$'\n\r\t']/ }
  ((${#what} > 200)) && what="${what:0:200}..."
  echo "BLOCKED [delete gate: $1]: $what. This cannot be undone, so the operator must do it by hand." >&2
  exit 2
}

INPUT=$(cat)
jq -e -s 'length == 1 and (.[0] | type == "object")' >/dev/null 2>&1 <<<"$INPUT" \
  || refuse "malformed payload" "the hook input is not one JSON object"
# str <filter>: a string field, or nothing. NUL becomes a space: bash cannot hold it.
str() { jq -j "$1 | if type == \"string\" then split(\"\\u0000\") | join(\" \") else empty end" <<<"$INPUT" 2>/dev/null; }
TOOL=$(str '.tool_name')
[[ -n $TOOL && $TOOL != Bash ]] && exit 0
jq -e '.tool_input.command | type == "string"' >/dev/null 2>&1 <<<"$INPUT" \
  || refuse "malformed payload" "a Bash call with no command string"
COMMAND=$(str '.tool_input.command')

# Fast path: no rm and no delete, nothing to judge.
LOWER=${COMMAND,,}
LOWER=${LOWER//[\"\'\\$'\n']/}
[[ $LOWER == *rm* || $LOWER == *delete* || $LOWER == *--del* || $LOWER == *remove* || $LOWER == *unlink* || $LOWER == *mv*/dev/null* ]] || exit 0

CWD=$(str '.cwd')
[[ -n $CWD && -d $CWD ]] || CWD=$PWD
CWD=$(realpath -m -- "$CWD")
HOME_REAL=$(realpath -m -- "${HOME:-/}")
CHECKOUT=$(git -C "$CWD" rev-parse --show-toplevel 2>/dev/null) && CHECKOUT=$(realpath -m -- "$CHECKOUT")
[[ $CHECKOUT == "$HOME_REAL" || $CHECKOUT == / ]] && CHECKOUT=
TMP_ROOT=$(realpath -m -- "${CLAUDE_CODE_TMPDIR:-/tmp}/claude-$(id -u)")
SESSION_DIR=
session=$(str '.session_id')
slug=$(str '.transcript_path')
slug=${slug%/*}
slug=${slug##*/}
safe='^[A-Za-z0-9._-]+$'
if [[ $session =~ $safe && $slug =~ $safe && $session != . && $session != .. && $slug != . && $slug != .. ]]; then
  SESSION_DIR=$TMP_ROOT/$slug/$session
fi

KEEP_LINE='[Rr][Mm]|[Dd][Ee][Ll][Ee][Tt][Ee]|--[Dd]el|[Rr]emove|[Uu]nlink|/dev/null|^[ \t{]*(cd|pushd)([ \t]|$)'

# shellcheck source=gates/shell-parse.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/shell-parse.sh"

SCAN=$(plain_text "$COMMAND" | strip_heredocs)

# expand_path <dir> <word>: the word as an absolute path, with ~, ~user,
# $HOME and ${HOME} expanded. Fails when it holds anything else that the
# shell would expand, or is relative to an unknown folder.
expand_path_r() {
  local dir=$1 w=$2 user home
  # shellcheck disable=SC2088,SC2016 # the literal text the command holds
  case $w in
    '~' | '~/'*) w=$HOME${w:1} ;;
    '~'*)
      user=${w%%/*}
      user=${user:1}
      home=$(getent passwd -- "$user" | cut -d: -f6) && [[ -n $home ]] || return 1
      w=$home${w:${#user}+1}
      ;;
    '$HOME' | '$HOME/'*) w=$HOME${w:5} ;;
    '${HOME}' | '${HOME}/'*) w=$HOME${w:7} ;;
  esac
  [[ $w == *[\$\`]* || $w == *\{*\}* ]] && return 1
  if [[ $w != /* ]]; then
    [[ -n $dir ]] || return 1
    w=$dir/$w
  fi
  REPLY=$w
}
# expand_path prints it; rm_args calls expand_path_r, so a long list of targets forks nothing (issue #21).
expand_path() {
  expand_path_r "$@" || return 1
  printf '%s\n' "$REPLY"
}

# braces <word>: the word with each {a,b} list expanded, as bash does; a
# {1..3} range or a nested list stays as it is. At most 1000 words.
braces() {
  local -a todo=("$1") parts=()
  local w alt n=0
  while ((${#todo[@]} && n < 1000)); do
    w=${todo[0]}
    todo=("${todo[@]:1}")
    if [[ $w =~ ^([^{]*)\{([^{}]*,[^{}]*)\}(.*)$ ]]; then
      IFS=, read -ra parts <<<"${BASH_REMATCH[2]},"
      for alt in "${parts[@]}"; do
        todo+=("${BASH_REMATCH[1]}$alt${BASH_REMATCH[3]}")
      done
    else
      printf '%s\n' "$w"
      n=$((n + 1))
    fi
  done
}

# canonical <abs>: the real path rm acts on, in REPLY. The last part is kept as it is
# (rm removes a symlink, not its target) unless the path ends in / or a dot.
# A path ends in / or a dot: its own real path. Otherwise: the real path of its parent.
# resolve_key <abs>: the path whose real path canonical needs.
resolve_key() {
  local p=$1
  if [[ $p == */ || $p == */. || $p == */.. ]]; then
    KEY=$p
  else
    KEY=${p%/*}
    KEY=${KEY:-/}
  fi
}
# REAL maps a path to its real path. resolve_all <abs>...: fills it with one realpath run for all
# the distinct paths, not one fork for each target (issue #21: 50,000 targets took minutes).
declare -A REAL=()
resolve_all() {
  local p key
  local -a keys=() out=()
  declare -A seen=()
  for p in "$@"; do
    resolve_key "$p"
    key=$KEY
    [[ -n ${seen[$key]+x} || -n ${REAL[$key]+x} || $key == *$'\n'* ]] && continue
    seen[$key]=1
    keys+=("$key")
  done
  ((${#keys[@]})) || return 0
  mapfile -t out < <(printf '%s\0' "${keys[@]}" | xargs -0 realpath -m -- 2>/dev/null)
  ((${#out[@]} == ${#keys[@]})) || return 0
  for ((p = 0; p < ${#keys[@]}; p++)); do
    REAL[${keys[p]}]=${out[p]}
  done
}
canonical() {
  local p=$1 parent
  resolve_key "$p"
  if [[ -n ${REAL[$KEY]+x} ]]; then
    parent=${REAL[$KEY]}
  else
    parent=$(realpath -m -- "$KEY")
  fi
  if [[ $p == */ || $p == */. || $p == */.. ]]; then
    REPLY=$parent
    return
  fi
  [[ $parent == / ]] && parent=
  REPLY=$parent/${p##*/}
}

# inside <path> <root>: true when path is root or below it.
inside() { [[ $2 == / || $1 == "$2" || $1 == "$2"/* ]]; }

# judge_target <path>: refuses a real path that cannot be safely deleted.
judge_target() {
  local t=$1 found
  [[ -n $SESSION_DIR ]] && inside "$t" "$SESSION_DIR" && return
  [[ $t == */.git || $t == */.git/* ]] && refuse "a checkout's .git folder (its history)" "rm -r $t"
  [[ $t == / || $t == "$HOME_REAL" ]] && refuse "root or home directory" "rm -r $t"
  inside "$t" "$TMP_ROOT" && refuse "another session's tmp folder" "rm -r $t"
  # The current checkout's root and every folder above it (short of home) hold .git. A find that
  # filters by name (ROOT_OK) may name the root: it deletes only matches.
  if [[ -n $CHECKOUT ]] && inside "$CHECKOUT" "$t" && { ((! ROOT_OK)) || [[ $t != "$CHECKOUT" ]]; }; then
    refuse "the current checkout or a folder above it (its .git)" "rm -r $t"
  fi
  [[ -n $CHECKOUT && ($t == "$CHECKOUT"/* || ($t == "$CHECKOUT" && $ROOT_OK == 1)) ]] && return
  [[ ${t%/*} == "$HOME_REAL" ]] && refuse "a path directly under home" "rm -r $t"
  [[ -L $t ]] && return
  [[ -e $t/.git ]] && refuse "a whole checkout" "rm -r $t"
  [[ -f $t/HEAD && -d $t/objects && -d $t/refs ]] && refuse "a whole bare repo" "rm -r $t"
  [[ -d $t ]] || return
  found=$(timeout 5 find "$t" -mindepth 1 -maxdepth 4 -name .git -print -quit 2>/dev/null)
  case $? in
    0 | 1) ;;
    *) refuse "a folder too big to check for checkouts" "rm -r $t" ;;
  esac
  [[ -n $found ]] && refuse "a folder that holds a checkout (${found%/.git})" "rm -r $t"
}

MAX_TARGETS=5000
ROOT_OK=0

# glob_outside <word>...: refuses an unquoted glob whose pattern lies outside the
# checkout and this session's folder (the shell would expand it over files the
# agent did not make). A quoted glob names a literal file, so it passes. The
# parser strips quotes, so a word counts as quoted when the command holds it
# wrapped in quotes; a word that is quoted in one place and bare in another, or that
# cannot be resolved ($VAR, an unknown ~user, a relative path after an unknown cd), is refused.
glob_outside() {
  local w x abs pre rest
  for x in "$@"; do
    # Brace expansion adds no glob character, so a word without one needs no expansion (and no fork) here.
    [[ $x == *[*?[]* ]] || continue
    while IFS= read -r w; do
      [[ $w == *[*?[]* ]] || continue
      rest=${COMMAND//"'$w'"/}
      rest=${rest//"\"$w\""/}
      [[ $rest != "$COMMAND" && $rest != *"$w"* ]] && continue
      expand_path_r "$dir" "$w" || refuse "a glob that cannot be resolved" "rm $w. Delete only files you made, each by its exact path"
      pre=${REPLY%%[*?[]*}
      pre=${pre%/*}
      abs=$(realpath -m -- "${pre:-/}")
      [[ -n $SESSION_DIR ]] && inside "$abs" "$SESSION_DIR" && continue
      [[ -n $CHECKOUT ]] && inside "$abs" "$CHECKOUT" && continue
      refuse "a glob outside the checkout" "rm $w. Delete only files you made, each by its exact path"
    done < <(braces "${x%%[<>]*}")
  done
}

# rm_args <dir> <word>...: the words after rm (or git rm). Judges each
# target when the delete is recursive.
rm_args() {
  local dir=$1 w ends=0 skip=0 recursive=0
  local -a targets=()
  shift
  for w in "$@"; do
    if ((skip)); then
      skip=0
      continue
    fi
    if ((! ends)) && [[ $w =~ ^[0-9]*(\&?[\<\>]+|[\<\>]+\&)(.*)$ ]]; then
      [[ -n ${BASH_REMATCH[2]} ]] || skip=1
      continue
    fi
    if ((ends)) || [[ $w != -* || $w == - ]]; then
      targets+=("$w")
    elif [[ $w == -- ]]; then
      ends=1
    elif [[ $w == --* ]]; then
      [[ ${#w} -gt 3 && recursive == "${w#--}"* ]] && recursive=1
    elif [[ $w == *[rR]* ]]; then
      recursive=1
    fi
  done
  glob_outside "${targets[@]}"
  ((recursive)) || return
  judge_targets "$dir" "${targets[@]}"
}

# judge_targets <dir> <word>...: judges each word as the target of a recursive
# delete. rm -r, find -delete, rsync --delete, mv to /dev/null and rmtree all
# come here. A word that holds a variable or a substitution the gate cannot
# resolve is refused: it could name anything.
judge_targets() {
  local dir=$1 w abs m any
  shift
  local -a targets=("$@")
  # The check costs time for each target. A hook that outlasts its timeout lets the delete run, so a list this long
  # is refused: the operator runs it by hand (issue #21). 5,000 targets take about 1 s; 50,000 took minutes.
  ((${#targets[@]} <= MAX_TARGETS)) || refuse "too many targets to check (${#targets[@]})" "rm -r ($((${#targets[@]})) targets)"
  mapfile -t targets < <(for w in "${targets[@]}"; do braces "${w%%[<>]*}"; done)
  local -a abss=()
  for w in "${targets[@]}"; do
    [[ -n $w ]] || continue
    if ! expand_path_r "$dir" "$w"; then
      [[ $w == *[\$\`]* || ($w != /* && $w != '~'* && -z $dir) ]] && refuse "a target the gate cannot resolve" "rm -r $w. Write the literal path"
      continue
    fi
    abss+=("$REPLY")
  done
  resolve_all "${abss[@]}"
  for abs in "${abss[@]}"; do
    if [[ $abs == *[*?[]* ]]; then
      any=0
      while IFS= read -r m; do
        any=1
        canonical "$m"
        judge_target "$REPLY"
      done < <(compgen -G "$abs" | head -n 2000)
      ((any)) && continue
    fi
    canonical "$abs"
    judge_target "$REPLY"
  done
}

# find_filter_ok <test> <pattern> <root>...: true when a find name, path or regex test cannot match Git's
# own files (.git and some names in it), as find would test them: -name on the base name, -path on the
# printed path, -regex on the whole path. A regex with anything but literals, `.` and `*` is not judged: false.
GIT_FILES=(.git .git/HEAD .git/config .git/index .git/packed-refs .git/pack-0123abcd.pack .git/objects/ab/cdef)
# shellcheck disable=SC2053 # the pattern is a glob on purpose
find_filter_ok() {
  local kind=$1 pat=$2 r f c ok=1 re
  shift 2
  [[ -n $pat ]] || return 1
  [[ $kind == -i* ]] && shopt -s nocasematch
  if [[ $kind == *regex ]]; then
    re=${pat//\\./}
    [[ $re == *[!A-Za-z0-9_./*-]* ]] && ok=0
  fi
  for r in "${@:-.}"; do
    r=${r%/}
    for f in "${GIT_FILES[@]}" .git/objects .git/objects/ab; do
      case $kind in
        -name | -iname)
          c=${f##*/}
          [[ $c == $pat ]] && ok=0
          ;;
        -regex | -iregex) ((ok)) && [[ $r/$f =~ ^($pat)$ ]] && ok=0 ;;
        *) [[ $r/$f == $pat ]] && ok=0 ;;
      esac
    done
  done
  shopt -u nocasematch
  ((ok))
}

# find_args <dir> <word>...: find with -delete or -exec rm deletes under its
# paths, as rm -r does.
find_args() {
  local dir=$1 w i j stop=0 del=0 filt=0 unf=0 ops=0 brace=0 bad=0 acted=0
  local -a paths=() opnds=()
  shift
  local -a a=("$@")
  for ((i = 0; i < ${#a[@]}; i++)); do
    w=${a[i]}
    if ((! stop)) && [[ $w =~ ^(-([HLP]|O[0-9]*)|--)$ ]]; then continue; fi
    if ((! stop)) && [[ $w != -* && $w != '(' && $w != '!' ]]; then
      paths+=("$w")
      continue
    fi
    stop=1
    case $w in
      -name | -iname | -path | -ipath | -wholename | -iwholename | -regex | -iregex)
        # Left to right: a test after the action filters nothing.
        if ((! acted)); then
          filt=1
          find_filter_ok "$w" "${a[i + 1]-}" "${paths[@]}" || bad=1
        fi
        ;;
      '!' | -not | -o | -or | , | '(') unf=1 ;;
      -delete)
        del=1
        ((filt)) || bad=1
        acted=1
        ;;
      -exec | -execdir | -ok | -okdir)
        [[ ${a[i + 1]-} == rm || ${a[i + 1]-} == */rm ]] || continue
        del=1
        ((filt)) || bad=1
        acted=1
        # The explicit operands of that rm are targets too ({} is the search result).
        for ((j = i + 2; j < ${#a[@]}; j++)); do
          [[ ${a[j]} == ';' || ${a[j]} == + ]] && break
          [[ ${a[j]} == '{}' ]] && brace=1
          [[ ${a[j]} == '{}' || ${a[j]} == -* ]] || {
            opnds+=("${a[j]}")
            ops=1
          }
        done
        ;;
    esac
  done
  ((del)) || return
  # An rm with operands and no {} deletes those operands, not the search result.
  ((ops && ! brace)) && paths=("${opnds[@]}") || paths+=("${opnds[@]}")
  # shortcut: a -name/-path/-regex test before the action that cannot match .git or a file in it means
  # matches only. A negation, -o, a group, an rm operand, an action before the test, a pattern that matches
  # a Git file or a regex it cannot judge takes the safe side. Other tests (-type, -mtime) count as a whole delete.
  ((filt && ! unf && ! ops && ! bad)) && ROOT_OK=1
  judge_targets "$dir" "${paths[@]:-.}"
  ROOT_OK=0
}

# rsync_args <dir> <word>...: --delete* (or --del) empties the destination: the
# last positional operand, past redirections and option values. -n and
# --dry-run delete nothing. A host:path destination is another machine.
rsync_args() {
  local dir=$1 w dest='' del=0 ends=0 skip=0
  shift
  for w in "$@"; do
    if ((skip)); then
      skip=0
      continue
    fi
    if [[ $w =~ ^[0-9]*(\&?[\<\>]+|[\<\>]+\&)(.*)$ ]]; then
      [[ -n ${BASH_REMATCH[2]} ]] || skip=1
      continue
    fi
    if ((ends)) || [[ $w != -* ]]; then
      dest=$w
    elif [[ $w == -- ]]; then
      ends=1
    elif [[ $w == --dry-run || $w =~ ^-[^-]*n ]]; then
      return
    elif [[ $w == --* ]]; then
      [[ $w == --del* ]] && del=1
      [[ $w != *=* && $w =~ ^--(rsh|exclude|include|exclude-from|include-from|filter|files-from|rsync-path|port|bwlimit|timeout|compare-dest|copy-dest|link-dest|backup-dir|suffix|log-file|partial-dir|temp-dir|chmod|chown|usermap|groupmap|max-size|min-size|out-format|password-file|block-size|modify-window|remote-option|iconv|skip-compress|address|sockopts|write-batch|read-batch|only-write-batch|checksum-choice|compress-choice|compress-level|max-delete|info|debug|stop-after|stop-at|cc)$ ]] && skip=1
    elif [[ $w =~ [efBTM]$ ]]; then
      skip=1
    fi
  done
  ((del)) && [[ -n $dest && ! $dest =~ ^[^/]*: ]] && judge_targets "$dir" "$dest"
}

# python_args <dir> <word>...: a literal path given to rmtree, os.remove,
# os.unlink or os.rmdir in the code of python -c.
python_args() {
  local dir=$1 w p
  local re='(rmtree|os\.(remove|unlink|rmdir))[[:space:]]*\([[:space:]]*(path[[:space:]]*=[[:space:]]*)?[rRbB]?["'"'"']([^"'"'"']+)["'"'"'](.*)$'
  shift
  for w in "$@"; do
    while [[ $w =~ $re ]]; do
      p=${BASH_REMATCH[4]}
      w=${BASH_REMATCH[5]}
      judge_targets "$dir" "$p"
    done
  done
}

# fail_closed <text>: a recursive rm, or a find or rsync that deletes, whose
# command line holds $( or a backtick. The parser turns the substitution into
# a line of its own, so the word it fills is gone by the time the target is
# judged. A quoted mention of such a command is refused too: refusing more is safe.
fail_closed() {
  local piece
  while IFS= read -r piece; do
    piece=${piece//[\"\'\\]/}
    # shellcheck disable=SC2016 # the literal text
    [[ $piece == *'$('* || $piece == *'`'* ]] || continue
    if [[ $piece =~ (^|[^[:alnum:]_.-])rm[[:space:]]+([^[:space:]]+[[:space:]]+)*(-[a-zA-Z]*[rR]|--recursive) ||
      $piece =~ (^|[^[:alnum:]_.-])find[[:space:]].*-(delete|exec|execdir|ok|okdir)([[:space:]]|$) ||
      $piece =~ (^|[^[:alnum:]_.-])rsync[[:space:]].*--del ]]; then
      refuse "a delete target that holds a substitution" "${piece:0:80}. Write the literal path"
    fi
  done < <(tr ';&|' '\n' <<<"$1")
}

# is_delete_method <word>...: true when the words set the HTTP method to
# DELETE: -X DELETE, -XDELETE, -sX DELETE, --request[=]DELETE, --method[=]DELETE.
is_delete_method() {
  local w prev=""
  for w in "$@"; do
    w=${w,,}
    [[ $prev == 1 && $w == delete ]] && return 0
    prev=""
    case $w in
      --request=delete | --method=delete) return 0 ;;
      --request | --method) prev=1 ;;
      --*) ;;
      -*x) prev=1 ;;
      -*xdelete) return 0 ;;
    esac
  done
  return 1
}

# api_resource <word>...: true when a word is the API path of a whole
# project, group, repo, org or space.
api_resource() {
  local w
  for w in "$@"; do
    w=${w,,}
    [[ $w == *://* ]] && w=/${w#*://*/}
    w=${w%%[?#]*}
    while [[ $w == */ ]]; do w=${w%/}; done
    [[ $w =~ (^|/)(projects|groups|orgs|organizations|spaces)/[^/]+$ || $w =~ (^|/)repos/[^/]+/[^/]+$ ]] && return 0
  done
  return 1
}

# first_args <word>...: the words from the first one that is not an option.
first_args() {
  while (($#)) && [[ $1 == -* ]]; do shift; done
  printf '%s\n' "$@"
}

RUNNERS=" bash sh zsh dash ash ksh fish su runuser watch "
# Wrappers that run the command after their options, and the options of each
# that take the next word as a value.
declare -A OPT_ARGS=(
  [sudo]=" -u -g -h -p -C -D -r -t -U -T --user --group --host --prompt --close-from --chdir --role --type --other-user --command-timeout "
  [doas]=" -u -C " [nice]=" -n --adjustment " [ionice]=" -c -n -p -P -u --class --classdata "
  [stdbuf]=" -i -o -e --input --output --error " [timeout]=" -s -k --signal --kill-after "
  [env]=" -u --unset " [flock]=" -w -E --timeout --conflict-exit-code " [exec]=" -a "
  [xargs]=" -a -d -E -I -L -n -P -s --arg-file --delimiter --max-args --max-procs --max-chars --max-lines "
  [nohup]=" " [command]=" " [builtin]=" " [setsid]=" " [chronic]=" " [unbuffer]=" " [time]=" "
  [busybox]=" " [run0]=" -u -D --user --chdir --unit --property --setenv "
)

# judge_text <dir> <remote> <depth> <text>: judges every command in text.
# remote=1 judges forge deletes only (the paths are on another machine).
judge_text() {
  local dir=$1 remote=$2 depth=$3 text line w
  local -a words=() next=()
  text=$(plain_text "$4")
  if ((depth > 4)); then
    [[ ${text,,} == *rm* || ${text,,} == *delete* ]] && refuse "commands nested too deep to check" "${text:0:80}"
    return
  fi
  while IFS= read -r line; do
    if [[ $line != "$SEG_END" ]]; then
      next+=("$line")
      continue
    fi
    words=("${next[@]}")
    next=()
    ((${#words[@]})) || continue
    while ((${#words[@]})) && [[ ${words[0]} == '{' || ${words[0]} == '!' || ${words[0]} =~ ^(then|do|else|elif|if|while|until|time)$ ]]; do
      words=("${words[@]:1}")
    done
    ((${#words[@]})) || continue
    if [[ ${words[0]} == cd || ${words[0]} == pushd ]]; then
      mapfile -t next < <(first_args "${words[@]:1}")
      w=${next[0]-~}
      next=()
      if [[ $w == - ]]; then
        dir=
      else
        dir=$(expand_path "$dir" "$w") || dir=
      fi
      continue
    fi
    judge_cmd "$dir" "$remote" "$depth" "${words[@]}"
  done < <(split_segments <<<"$text" | split_words)
}

# judge_cmd <dir> <remote> <depth> <word>...: one simple command. Finds the
# program at command position past assignments and wrappers.
judge_cmd() {
  local dir=$1 remote=$2 depth=$3 prog w i
  shift 3
  local -a a=("$@") rest=()
  while ((${#a[@]})); do
    w=${a[0]}
    if [[ $w =~ ^[A-Za-z_][A-Za-z0-9_]*= || $w =~ ^[0-9]*[\<\>] ]]; then
      a=("${a[@]:1}")
      continue
    fi
    prog=${w##*/}
    if [[ -n ${OPT_ARGS[$prog]-} ]]; then
      a=("${a[@]:1}")
      # Options; those in OPT_ARGS take the next word as their value.
      while ((${#a[@]})) && [[ ${a[0]} == -* ]]; do
        w=${a[0]}
        a=("${a[@]:1}")
        [[ $w == -- ]] && break
        if [[ $prog == env && ($w == -C || $w == --chdir) ]]; then
          dir=$(expand_path "$dir" "${a[0]-}") || dir=
          a=("${a[@]:1}")
        elif [[ $prog == env && ($w == -S || $w == --split-string) ]]; then
          judge_text "$dir" "$remote" $((depth + 1)) "${a[*]}"
          return
        elif [[ ${OPT_ARGS[$prog]-} == *" $w "* ]]; then
          a=("${a[@]:1}")
        fi
      done
      [[ $prog == env ]] && while ((${#a[@]})) && [[ ${a[0]} =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; do a=("${a[@]:1}"); done
      # timeout DURATION and flock FILE come before the command.
      [[ $prog == timeout || $prog == flock ]] && a=("${a[@]:1}")
    else
      break
    fi
  done
  ((${#a[@]})) || return
  prog=${a[0]##*/}
  rest=("${a[@]:1}")

  if [[ $RUNNERS == *" $prog "* || $prog == ssh ]]; then
    [[ $prog == ssh ]] && remote=1
    for w in "${rest[@]}"; do
      [[ $w == *[[:space:]]* || $w == *"$QUOTED_NL"* ]] && judge_text "$dir" "$remote" $((depth + 1)) "$(word_text "$w")"
    done
    return
  fi
  case $prog in
    eval) judge_text "$dir" "$remote" $((depth + 1)) "$(word_text "${rest[*]}")" ;;
    rm) ((remote)) || rm_args "$dir" "${rest[@]}" ;;
    find) ((remote)) || find_args "$dir" "${rest[@]}" ;;
    rsync) ((remote)) || rsync_args "$dir" "${rest[@]}" ;;
    python*) ((remote)) || python_args "$dir" "${rest[@]}" ;;
    mv)
      if ((! remote)) && [[ ${rest[-1]-} == /dev/null ]]; then
        mapfile -t a < <(first_args "${rest[@]::${#rest[@]}-1}")
        ((${#a[@]})) && judge_targets "$dir" "${a[@]}"
      fi
      ;;
    git)
      for ((i = 0; i < ${#rest[@]}; i++)); do
        case ${rest[i]} in
          -C)
            ((i++))
            dir=$(expand_path "$dir" "${rest[i]-}") || dir=
            ;;
          -c | --git-dir | --work-tree | --namespace | --exec-path | --config-env | --attr-source) ((i++)) ;;
          -*) ;;
          *) break ;;
        esac
      done
      # git rm --cached deletes no file.
      [[ ${rest[i]-} == rm && " ${rest[*]:i+1} " != *" --cached "* ]] && ((! remote)) && rm_args "$dir" "${rest[@]:i+1}"
      ;;
    gh | glab | tea)
      local -a a=()
      local skip_next=0
      for w in "${rest[@]}"; do
        if ((skip_next)); then
          skip_next=0
          continue
        fi
        case $w in
          -R | --repo | --hostname | -H | --login)
            skip_next=1
            continue
            ;;
          -*)
            continue
            ;;
        esac
        a+=("$w")
      done
      if [[ ${a[0]-} == repo || ($prog == tea && ${a[0]-} == repos) ]] && [[ ${a[1]-} =~ ^(delete|rm|remove)$ ]]; then
        refuse "forge repo delete" "$prog ${a[0]} ${a[1]} ${a[2]-}"
      fi
      if [[ ${a[0]-} == api ]] && is_delete_method "${rest[@]}" && api_resource "${a[@]:1}"; then
        refuse "forge API delete of a whole repo, project or org" "$prog api DELETE"
      fi
      ;;
    odev)
      if [[ " ${rest[*]} " == *" api "* ]] && api_resource "${rest[@]}"; then
        if is_delete_method "${rest[@]}"; then
          refuse "forge API delete of a whole project" "odev api DELETE"
        fi
        for w in "${rest[@]}"; do
          if [[ ${w^^} == DELETE ]]; then
            refuse "forge API delete of a whole project" "odev api DELETE"
          fi
        done
      fi
      ;;
    docmost)
      for ((i = 0; i < ${#rest[@]}; i++)); do
        case ${rest[i]} in
          --url | --email | --password | --auth-token) ((i++)) ;;
          -*) ;;
          *) break ;;
        esac
      done
      [[ ${rest[i]-} == delete-space ]] && refuse "wiki space delete" "docmost delete-space"
      ;;
    curl | wget | http | https | xh | xhs | curlie)
      for w in "${rest[@]}"; do
        [[ ${w,,} == *api/spaces/delete* ]] && refuse "wiki space delete" "$prog .../api/spaces/delete"
      done
      if [[ $prog =~ ^(http|https|xh|xhs|curlie)$ ]]; then
        for w in "${rest[@]}"; do
          [[ ${w,,} == delete ]] && api_resource "${rest[@]}" && refuse "forge or wiki API delete of a whole repo, project, org or space" "$prog DELETE"
        done
      fi
      is_delete_method "${rest[@]}" && api_resource "${rest[@]}" \
        && refuse "forge or wiki API delete of a whole repo, project, org or space" "$prog -X DELETE"
      ;;
  esac
}

# A comment read wrongly can hide a command, and so can an apostrophe in a real
# comment read as a quote. Read it both ways: each read refuses by itself.
fail_closed "$SCAN"
judge_text "$CWD" 0 0 "$SCAN"
if [[ $SCAN == *'#'* ]]; then
  COMMENTS=keep judge_text "$CWD" 0 0 "$SCAN"
fi
exit 0
