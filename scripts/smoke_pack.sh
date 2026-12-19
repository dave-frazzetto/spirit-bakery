#!/usr/bin/env bash
# Exports the Web preset as a .pck and plays the debug "skip to first generated room" flow from the pack alone
# (no project folder), the way the web build runs. Fails when a packed resource is missing or damaged.
#   GODOT=/path/to/godot scripts/smoke_pack.sh
set -euo pipefail
GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
"$GODOT" --headless --path "$ROOT" --export-pack Web "$TMP/game.pck" > "$TMP/export.log" 2>&1 || { cat "$TMP/export.log"; exit 1; }
cd "$TMP"
out="$("$GODOT" --headless --main-pack "$TMP/game.pck" res://tools/smoke/pack_smoke.tscn 2>&1 || true)"
echo "$out" | grep -E "PACK_SMOKE|RoomPlanner|DungeonRun:|SCRIPT ERROR" || true
echo "$out" | grep -q "PACK_SMOKE ok"
