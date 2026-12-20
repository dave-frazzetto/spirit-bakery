#!/usr/bin/env bash
# Exports the "macOS" (universal) and "Windows" (x86_64, pck embedded in the exe) presets of export_presets.cfg into zips
# with the build tag in their names.
#
#   scripts/build_desktop.sh [all|macos|windows] [OUT_DIR]     default: all, ../spirit-bakery-builds (outside the repo)
#
# Writes OUT_DIR/spirit-bakery-<platform>-<YYYYMMDD-HHMMSS>.zip and prints "BUILD_TAG=<tag>" as the last line.
# Requires an imported project and the macOS / Windows export templates of the same Godot version. GODOT overrides the
# Godot binary, BUILD_TAG the tag (to match a web build). The macOS app is only signed ad hoc and the exe not at all:
# both systems warn about a downloaded copy on its first start.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
PLATFORM="${1:-all}"
OUT_DIR="${2:-../spirit-bakery-builds}"
TAG="${BUILD_TAG:-$(date -u +%Y%m%d-%H%M%S)}"
case "$PLATFORM" in all|macos|windows) ;; *) echo "usage: $0 [all|macos|windows] [OUT_DIR]" >&2; exit 2 ;; esac

mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

if [[ "$PLATFORM" != windows ]]; then
  ZIP="$OUT_DIR/spirit-bakery-macos-$TAG.zip"
  "$GODOT" --headless --path . --export-release macOS "$TMP/macos.zip"
  # Godot can exit 0 after a failed export: check the file is really there.
  [[ -s "$TMP/macos.zip" ]] || { echo "BUILD_DESKTOP: macOS export failed" >&2; exit 1; }
  mv "$TMP/macos.zip" "$ZIP"
  echo "BUILD_DESKTOP: $ZIP"
fi
if [[ "$PLATFORM" != macos ]]; then
  ZIP="$OUT_DIR/spirit-bakery-windows-$TAG.zip"
  "$GODOT" --headless --path . --export-release Windows "$TMP/Spirit Bakery.exe"
  [[ -s "$TMP/Spirit Bakery.exe" ]] || { echo "BUILD_DESKTOP: Windows export failed" >&2; exit 1; }
  (cd "$TMP" && zip -q "$ZIP" "Spirit Bakery.exe")
  echo "BUILD_DESKTOP: $ZIP"
fi
echo "BUILD_TAG=$TAG"
