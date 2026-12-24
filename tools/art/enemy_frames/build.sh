#!/usr/bin/env bash
# Builds an enemy's animation frames from its drawing, imports them and writes the game's SpriteFrames.
# Usage: tools/art/enemy_frames/build.sh [enemy_id]   (default strange_creature), from the project root.
set -euo pipefail
ID="${1:-strange_creature}"
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
DIR="assets/art/enemies/$ID"
"$GODOT" --headless --path . -s tools/art/enemy_frames/build_enemy_frames.gd -- "$ID"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
# Pixel art stays lossless and sharp in 3D: never let Godot switch the frames to VRAM compression.
for f in "$DIR"/frames/*.png.import "$DIR"/*.png.import; do
	[ -f "$f" ] && sed -i '' 's/^detect_3d\/compress_to=.*/detect_3d\/compress_to=0/' "$f"
done
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . -s tools/art/enemy_frames/build_enemy_frames.gd -- "$ID"
