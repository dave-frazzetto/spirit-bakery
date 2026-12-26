#!/usr/bin/env bash
# Exports a character's or an enemy's frames from its Pixelorama projects, imports them and writes the game's
# SpriteFrames. Usage: tools/art/character_frames/build.sh [id]   (default witch), from the project root.
set -euo pipefail
ID="${1:-witch}"
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
DIR="assets/art/characters/$ID"
[ -f "assets/art/enemies/$ID/$ID.pxo" ] && DIR="assets/art/enemies/$ID"
"$GODOT" --headless --path . -s tools/art/character_frames/build_character_frames.gd -- "$ID"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
# Pixel art stays lossless and sharp in 3D: never let Godot switch the frames to VRAM compression.
for f in "$DIR"/frames/*.png.import "$DIR"/*.png.import; do
	[ -f "$f" ] && sed -i '' 's/^detect_3d\/compress_to=.*/detect_3d\/compress_to=0/' "$f"
done
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . -s tools/art/character_frames/build_character_frames.gd -- "$ID"
