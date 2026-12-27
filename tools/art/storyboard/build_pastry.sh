#!/bin/sh
# Draws the first pastry time's storyboard sketches into assets/art/story/first_pastry/ (pastry.js; the intro's build.sh and panels.js stay untouched).
# Usage: build_pastry.sh [number ...]  (default: all). Needs Google Chrome (CHROME overrides its path). Same input, same picture.
set -e
here=$(cd "$(dirname "$0")" && pwd); out="$here/../../../assets/art/story/first_pastry"; mkdir -p "$out"
export here out CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
draw() {
	n=$1; name=$(sed -n "s/^\['\([a-z_]*\)',.*/\1/p" "$here/pastry.js" | sed -n "${n}p")
	tmp=$(mktemp -d); "$CHROME" --headless=new --user-data-dir="$tmp" --allow-file-access-from-files --hide-scrollbars \
		--window-size=1920,1080 --virtual-time-budget=4000 --screenshot="${DRAW_OUT:-$out}/$(printf %02d "$n")_$name.png" "file://$here/pastry.html?p=$n" >/dev/null 2>&1
	rm -rf "$tmp"; echo "$n $name"
}
if [ "$1" = --one ]; then draw "$2"; exit; fi
[ $# -gt 0 ] || set -- $(seq "$(grep -c "^\['" "$here/pastry.js")")
# Drawn into a temporary folder, then installed in one step (tools/art/claude_art.gd): a sketch the owner has redrawn
# is not drawn over, and then nothing is installed.
DRAW_OUT=$(mktemp -d); export DRAW_OUT; trap 'rm -rf "$DRAW_OUT"' EXIT
printf '%s\n' "$@" | xargs -P 3 -n 1 "$0" --one
for n in "$@"; do
	f=$(printf %02d "$n")_$(sed -n "s/^\['\([a-z_]*\)',.*/\1/p" "$here/pastry.js" | sed -n "${n}p").png
	shift; set -- "$@" "$DRAW_OUT/$f" "$out/$f"
done
"${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}" --headless --path "$here/../../.." -s tools/art/claude_art.gd -- install "$@"
