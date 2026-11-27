#!/usr/bin/env bash
# Source this: it reads scripts/forge/vocab.tsv, the forge vocabulary.
#   vocab GROUP WORD COLUMN   print one cell of the row; COLUMN is onedev or github
# Fails, and prints nothing, when the row is missing. No jq: awk reads the file.
vocab() {
  awk -F'\t' -v g="$1" -v w="$2" -v c="$([[ "$3" == onedev ]] && echo 3 || echo 4)" \
    '$1 == g && $2 == w { print $c; found = 1 } END { exit !found }' "${VOCAB_FILE:-$(dirname "${BASH_SOURCE[0]}")/vocab.tsv}"
}
