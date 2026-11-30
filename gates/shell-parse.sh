#!/bin/bash
# Shared shell command parser sourced by block-dangerous-git.sh and block-destructive-delete.sh.
# Callers set KEEP_LINE before invoking split_words.

# strip_heredocs: the command with every heredoc body removed; the line that
# opens it stays. A heredoc fed to a shell is commands, so its body stays. It
# reads the line as the shell does: <<< and quoted or commented text open no
# heredoc, and neither does a shift in (( )). A $(...) or `...` inside double
# quotes is commands, so a heredoc can open there. A quote stays open across
# lines.
strip_heredocs() {
  LC_ALL=C awk '
  function heredoc_delim(line, i, n, c, rest, d, found) {
    n = length(line); found = ""
    for (i = 1; i <= n; i++) {
      c = substr(line, i, 1)
      if (q == "\047") { if (c == q) q = ""; continue }
      if (c == "\\") { i++; continue }
      if (c == "`") {
        if (top > 0 && tick[top]) q = saved[top--]
        else { saved[++top] = q; tick[top] = 1; depth[top] = 0; q = "" }
        continue
      }
      if (q == "\"") {
        if (substr(line, i, 2) == "$(" && substr(line, i + 2, 1) != "(") {
          saved[++top] = q; tick[top] = 0; depth[top] = 0; q = ""; i++
        } else if (c == q) q = ""
        continue
      }
      if (top > 0 && !tick[top]) {
        if (c == "(") depth[top]++
        if (c == ")") { if (depth[top] > 0) depth[top]--; else q = saved[top--] }
      }
      if (c == "\047" || c == "\"") { q = c; continue }
      if (c == "#" && (i == 1 || substr(line, i - 1, 1) ~ /[ \t;&|(]/)) break
      if (substr(line, i, 2) == "((") {
        d = index(substr(line, i + 2), "))")
        if (!d) break
        i += d + 2; continue
      }
      if (substr(line, i, 3) == "<<<") { i += 2; continue }
      if (found == "" && substr(line, i, 2) == "<<") {
        rest = substr(line, i + 2)
        # A delimiter this cannot read opens nothing, so its body stays in the
        # scan: that can only refuse more.
        if (match(rest, /^-?[ \t]*[\\"\047]?[A-Za-z_][A-Za-z0-9_]*["\047]?/) \
            && substr(rest, RLENGTH + 1, 1) ~ /^($|[ \t;&|)<>])/) {
          d = substr(rest, 1, RLENGTH); sub(/^-?[ \t]*/, "", d); gsub(/[\\"\047]/, "", d); found = d
          i += 1 + RLENGTH
        } else i++
      }
    }
    return found
  }
  delim != "" { line = $0; sub(/^[\t ]+/, "", line); if (line == delim) delim = ""; next }
  {
    print
    found = heredoc_delim($0)
    # A heredoc that cat or tee writes to a file is data, whatever the file is
    # called (deploy.sh, ~/.ssh/x). Any other line that names a shell keeps its
    # body in the scan.
    shell = $0 ~ /(^|[^A-Za-z0-9_])(bash|sh|zsh|eval|source|ssh|xargs)([^A-Za-z0-9_]|$)/
    real_shell = $0 ~ /(^|[^A-Za-z0-9_.])(bash|sh|zsh|eval|source|ssh|xargs)([^A-Za-z0-9_.]|$)/
    writes = $0 ~ /(^|[;&])[ \t]*(cat|tee)[ \t][^|;&]*<<[^|]*$/
    if (found != "" && (!shell || (writes && !real_shell))) delim = found
  }'
}

# split_segments: one command per line. Splits on && || ; | & ( ) and
# newlines, not inside quotes, so a quoted message that names a command is
# text. The body of $(...) and `...` runs, also inside double quotes, so it
# becomes a command line of its own. A newline inside quotes becomes $QUOTED_NL
# (word_text restores it). A backslash-newline joins two lines and a comment is
# dropped, as the shell does, so a backslash in a comment joins nothing. With
# COMMENTS=keep a comment stays, for the second read that callers make.
QUOTED_NL=$'\x1f'
split_segments() {
  LC_ALL=C awk -v nl="$QUOTED_NL" -v comments="${COMMENTS:-drop}" '
    { buf = buf $0 "\n" }
    END {
      n = length(buf); q = ""; top = 0; dep[0] = 0; esc = -1
      for (i = 1; i <= n; i++) {
        c = substr(buf, i, 1); d = substr(buf, i, 2)
        if (c == "\n" && q != "") c = nl
        if (q == "\047") { if (c == "\047") q = ""; printf "%s", c; continue }
        if (q == "$\047") {
          if (c == "\\") { printf "%s", d; i++; continue }
          if (c == "\047") q = ""
          printf "%s", c; continue
        }
        if (c == "\\") { if (substr(buf, i + 1, 1) != "\n") printf "%s", d; i++; esc = i; continue }
        if (d == "$(" && substr(buf, i + 2, 1) != "(") {
          saved[++top] = q; bq[top] = 0; dep[top] = 0; q = ""; i++; printf "\n"; continue
        }
        if (c == "`") {
          if (top > 0 && bq[top]) q = saved[top--]
          else { saved[++top] = q; bq[top] = 1; dep[top] = 0; q = "" }
          printf "\n"; continue
        }
        if (q == "\"") { if (c == "\"") q = ""; printf "%s", c; continue }
        if (d == "${") brace++
        if (c == "}" && brace > 0) brace--
        if (comments == "drop" && c == "#" && !brace && esc != i - 1 && (i == 1 || substr(buf, i - 1, 1) ~ /[ \t\n;&|(]/)) {
          while (i < n && substr(buf, i + 1, 1) != "\n") i++
          continue
        }
        if (c == "\"" || c == "\047") { q = c; p = c; printf "%s", c; continue }
        if (d == "$\047") { q = d; p = d; printf "%s", d; i++; continue }
        if (d == "&&" || d == "||") { printf "\n"; i++; continue }
        if (c == "(") { dep[top]++; printf "\n"; continue }
        if (c == ")") {
          if (dep[top] > 0) dep[top]--
          else if (top > 0 && !bq[top]) q = saved[top--]
          printf "\n"; continue
        }
        if (c == ";" || c == "|" || c == "\n") { printf "\n"; p = c; continue }
        # A lone & ends a command; >& and &> are redirections.
        if (c == "&" && p != ">" && substr(buf, i + 1, 1) != ">") { printf "\n"; p = c; continue }
        p = c
        printf "%s", c
      }
      printf "\n"
    }'
}

# split_words: the words of each command line, one per line, quotes removed,
# then a line that holds only $SEG_END. A quoted word keeps its spaces. Only a
# line that matches $KEEP_LINE, with its quotes removed, matters, so the rest
# are dropped here, in one fork.
SEG_END=$'\x1e'
split_words() {
  LC_ALL=C awk -v rs="$SEG_END" -v keep="${KEEP_LINE:-.}" '
  {
    bare = $0
    gsub(/["\047\\]/, "", bare)
    if (bare !~ keep) next
    # substr() on $0 rescans the record in gawk, which made a long command quadratic (issue #340).
    line = $0; n = length(line); w = ""; have = 0; q = ""
    for (i = 1; i <= n; i++) {
      c = substr(line, i, 1); nx = substr(line, i + 1, 1)
      if (q == "\047") { if (c == "\047") q = ""; else w = w c; continue }
      if (q == "$\047") {
        if (c == "\\") { w = w nx; i++; continue }
        if (c == "\047") q = ""; else w = w c
        continue
      }
      if (q == "\"") {
        if (c == "\\" && index("\"\\$`", nx)) { w = w nx; i++; continue }
        if (c == "\"") q = ""; else w = w c
        continue
      }
      if (c == "\\") { w = w nx; i++; have = 1; continue }
      if (c == "\047" || c == "\"") { q = c; have = 1; continue }
      if (c == "$" && nx == "\047") { q = "$\047"; i++; have = 1; continue }
      if (c == " " || c == "\t") { if (have) print w; w = ""; have = 0; continue }
      w = w c; have = 1
    }
    if (have) print w
    print rs
  }'
}

# plain_text <text>: the text with the parser's own markers taken out, because
# they cannot come from the command.
plain_text() {
  local t=${1//$SEG_END/ }
  printf '%s' "${t//$QUOTED_NL/ }"
}

# word_text <word>: a quoted word's text with its newlines restored.
word_text() { printf '%s' "${1//$QUOTED_NL/$'\n'}"; }
