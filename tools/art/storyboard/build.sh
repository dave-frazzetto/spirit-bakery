#!/bin/sh
# Draws the intro's storyboard sketches into assets/art/story/intro/. Usage: build.sh [number ...]  (default: all)
# Needs Google Chrome (CHROME overrides its path). Same input, same picture: every sketch has its own seed.
set -e
here=$(cd "$(dirname "$0")" && pwd); out="$here/../../../assets/art/story/intro"; mkdir -p "$out"
export here out CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
draw() {
	n=$1; name=$(sed -n "s/^\['\([a-z_]*\)',.*/\1/p" "$here/panels.js" | sed -n "${n}p")
	tmp=$(mktemp -d); "$CHROME" --headless=new --user-data-dir="$tmp" --allow-file-access-from-files --hide-scrollbars \
		--window-size=1920,1080 --virtual-time-budget=4000 --screenshot="$out/$(printf %02d "$n")_$name.png" "file://$here/index.html?p=$n" >/dev/null 2>&1
	rm -rf "$tmp"; echo "$n $name"
}
if [ "$1" = --one ]; then draw "$2"; exit; fi
[ $# -gt 0 ] || set -- $(seq "$(grep -c "^\['" "$here/panels.js")")
# The sketches the owner has redrawn are not drawn over (tools/art/claude_art.gd refuses and the script stops).
files=$(for n in "$@"; do echo "$out/$(printf %02d "$n")_$(sed -n "s/^\['\([a-z_]*\)',.*/\1/p" "$here/panels.js" | sed -n "${n}p").png"; done)
claude_art() { "${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}" --headless --path "$here/../../.." -s tools/art/claude_art.gd -- "$@"; }
IFS='
'
claude_art begin $files
unset IFS
printf '%s\n' "$@" | xargs -P 3 -n 1 "$0" --one
IFS='
'
claude_art register $files
