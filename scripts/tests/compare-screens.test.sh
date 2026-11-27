#!/usr/bin/env bash
# Happy-path test for skills/herdr/assets/compare-screens.sh with the real tools (it skips, with a reason, when they are absent).
#   scripts/tests/compare-screens.test.sh
set -Eeuo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
script=$here/../../skills/herdr/assets/compare-screens.sh
for tool in playwright magick; do
  command -v "$tool" >/dev/null || {
    printf 'skip  %s is not on PATH\n' "$tool"
    exit 0
  }
done
root=$(mktemp -d "${TMPDIR:-/tmp}/compare-screens-test.XXXXXX")
trap 'rm -rf -- "$root"' EXIT

printf '<body style="margin:0"><div style="width:300px"><p>%s</p></div>' "$(printf 'line<br>%.0s' {1..80})" >"$root/narrow.html"
printf '<body style="margin:0"><h1>Short</h1>' >"$root/wide.html"
magick -size 800x600 xc:tomato "$root/mock.png"

fail=0
expect() {
  if [[ $3 == "$2" ]]; then printf 'ok    %s\n' "$1"; else
    printf 'FAIL  %s\n      want: %s\n      got:  %s\n' "$1" "$2" "$3"
    fail=1
  fi
}

env -u DISPLAY -u WAYLAND_DISPLAY "$script" "$root/narrow.html" "$root/wide.html" "$root/out" --widths 390,800 >/dev/null
expect 'writes 3 PNGs for each width' 6 "$(find "$root/out" -name '*.png' | wc -l)"
expect 'compare is twice the width' 780 "$(magick identify -format %w "$root/out/390-compare.png")"
expect 'the narrow page is the taller' 1 "$(($(magick identify -format %h "$root/out/800-left.png") > $(magick identify -format %h "$root/out/800-right.png") ? 1 : 0))"
expect 'a short page shows its own length, not the 900 px viewport' 1 "$(($(magick identify -format %h "$root/out/800-right.png") < 900 ? 1 : 0))"
env -u DISPLAY -u WAYLAND_DISPLAY "$script" "$root/mock.png" "$root/wide.html" "$root/out2" --widths 390 >/dev/null
expect 'an image mock-up works' 780 "$(magick identify -format %w "$root/out2/390-compare.png")"
no_magick=$(PATH=/nonexistent "$(command -v bash)" "$script" a b "$root/out3" 2>&1 >/dev/null || true)
expect 'a missing tool refuses in one line and writes nothing' 'compare-screens: playwright is not on PATH' "$no_magick"
[[ ! -e $root/out3 ]] || fail=1
dead=$("$script" http://127.0.0.1:9/ "$root/wide.html" "$root/out4" 2>&1 >/dev/null || true)
expect 'a URL that does not answer is refused' 'compare-screens: http://127.0.0.1:9/ does not answer, or answers with an error' "$dead"
[[ ! -e $root/out4 ]] || fail=1
exit "$fail"
