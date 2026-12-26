#!/usr/bin/env bash
# Packs the Pixelorama extension from its sources. No built file is kept in the repo: what runs is what can be read.
# Usage: tools/pixelorama_mcp/build_extension.sh [output folder]   (default ../spirit-bakery-builds/pixelorama)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
OUT="${1:-$REPO/../spirit-bakery-builds/pixelorama}"
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
# Run from an empty project: the game itself is not needed.
EMPTY="$(mktemp -d)"
trap 'rm -rf "$EMPTY"' EXIT
touch "$EMPTY/project.godot"
"$GODOT" --headless --path "$EMPTY" -s "$HERE/extension/pack.gd" -- "$HERE/extension" "$OUT/SpiritBakeryBridge.pck" | tee "$EMPTY/log"
grep -q "^EXTENSION_PACKED" "$EMPTY/log"
