#!/bin/bash
# build.sh: draws the main menu's night street (draw_street.gd), makes the .pxo of every piece and installs both in
# assets/art/street. No window. A drawing the owner changed is refused and nothing is installed. Ends with CLAUDE_ART_DONE.
set -e
GODOT=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
cd "$(dirname "$0")/../../.."
OUT=$(mktemp -d); trap 'rm -rf "$OUT"' EXIT
"$GODOT" --headless --path . -s tools/art/street/draw_street.gd -- "$OUT" 2>&1 | grep STREET_DRAWN
PAIRS=()
for frame in "$OUT"/*_1.png; do
	piece=$(basename "$frame" _1.png)
	"$GODOT" --headless --path . -s tools/art/new_pxo.gd -- "$OUT/$piece.pxo" $(ls "$OUT/$piece"_[0-9].png) 2>&1 | grep NEW_PXO_DONE > /dev/null
	PAIRS+=("$OUT/$piece.png" "assets/art/street/$piece.png" "$OUT/$piece.pxo" "assets/art/street/$piece.pxo")
done
"$GODOT" --headless --path . -s tools/art/claude_art.gd -- install "${PAIRS[@]}" 2>&1 | grep CLAUDE_ART
