#!/usr/bin/env bash
# Shows two screens side by side at each width, so a verifier can see layout drift against an approved mock-up.
#   compare-screens.sh <left> <right> <out dir> [--widths 390,1440,2560]
# A side is a URL, a local HTML file (rendered) or a local image (a static mock-up, scaled to the width).
# Writes outputs to a temp dir first and only populates <out dir> after all renders succeed.
# Exit 0: done. 1: a tool or input is missing (one stderr line, nothing written). 2: wrong arguments.
set -Eeuo pipefail
shopt -s inherit_errexit
trap 'printf "%s: line %d: %s exited %d\n" "${0##*/}" "$LINENO" "$BASH_COMMAND" "$?" >&2' ERR

die() {
  printf 'compare-screens: %s\n' "$1" >&2
  exit 1
}

widths=390,1440,2560
args=()
while (($#)); do
  case $1 in
    --widths)
      (($# > 1)) || {
        printf 'usage: compare-screens.sh <left> <right> <out dir> [--widths 390,1440,2560]\n' >&2
        exit 2
      }
      widths=$2
      shift 2
      ;;
    *)
      args+=("$1")
      shift
      ;;
  esac
done
((${#args[@]} == 3)) || {
  printf 'usage: compare-screens.sh <left> <right> <out dir> [--widths 390,1440,2560]\n' >&2
  exit 2
}
[[ $widths =~ ^[1-9][0-9]*(,[1-9][0-9]*)*$ ]] || {
  printf 'compare-screens: --widths takes numbers above 0, like 390,1440\n' >&2
  exit 2
}
left=${args[0]} right=${args[1]} out=${args[2]}

for tool in playwright magick; do
  command -v "$tool" >/dev/null || die "$tool is not on PATH"
done
for side in "$left" "$right"; do
  [[ $side == http://* || $side == https://* || $side == file://* || -f $side ]] || die "$side is not a URL or a file"
  if [[ $side == http://* || $side == https://* ]]; then
    command -v curl >/dev/null || die "curl is not on PATH"
    curl -fsS -o /dev/null --max-time 20 -- "$side" 2>/dev/null || die "$side does not answer, or answers with an error"
  fi
done

render() {
  local src=$1 w=$2 png=$3
  if [[ -f $src && $(file -b --mime-type "$src") == image/* ]]; then
    magick "$src" -resize "${w}x" "$png"
    return
  fi
  [[ -f $src ]] && src=file://$(realpath "$src")
  env -u DISPLAY -u WAYLAND_DISPLAY playwright screenshot -b firefox --full-page --viewport-size "$w,900" "$src" "$tmp/shot.png" \
    >/dev/null 2>"$tmp/playwright.err" || die "playwright could not render $src: $(grep -m1 -i error "$tmp/playwright.err" || tail -n1 "$tmp/playwright.err")"
  magick -quiet "$tmp/shot.png" -define trim:edges=south -trim +repage -background white -gravity north -extent "${w}x" "$png"
}

# Escape % and prevent leading @file interpretation in ImageMagick label:.
label() { # label <text> <width> <png>
  local safe=${1//%/%%}
  safe=${safe#@}
  magick -background '#222' -fill white -gravity west -size "${2}x28" -pointsize 16 "label: ${safe} @ ${2}px" "$3"
}

tmp=$(mktemp -d "${TMPDIR:-/tmp}/compare-screens.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/stage"
summary=()

IFS=, read -ra list <<<"$widths"
for w in "${list[@]}"; do
  for side in left right; do
    src=$left
    [[ $side == right ]] && src=$right
    render "$src" "$w" "$tmp/$side.png"
    label "$src" "$w" "$tmp/$side-label.png"
    magick "$tmp/$side-label.png" "$tmp/$side.png" -append "$tmp/stage/$w-$side.png"
    summary+=("$out/$w-$side.png  height $(magick identify -format %h "$tmp/$side.png")px")
  done
  magick "$tmp/stage/$w-left.png" "$tmp/stage/$w-right.png" -background '#888' -gravity north +append "$tmp/stage/$w-compare.png"
  summary+=("$out/$w-compare.png")
done

mkdir -p "$out"
mv "$tmp/stage/"*.png "$out/"
printf '%s\n' "${summary[@]}"
