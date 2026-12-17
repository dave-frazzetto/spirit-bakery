#!/usr/bin/env bash
# Exports the "Web" preset (export_presets.cfg, threads off so it runs without COOP/COEP headers, e.g. on GitHub Pages)
# and zips it with the build tag in the name.
#
#   scripts/build_web.sh [OUT_DIR]     default OUT_DIR: ../spirit-bakery-builds (outside the repo)
#
# Writes OUT_DIR/web/ (index.html + files, plus version.txt with the build tag and commit) and
# OUT_DIR/spirit-bakery-web-<YYYYMMDD-HHMMSS>.zip. Prints the tag as the last line "BUILD_TAG=<tag>".
# Requires an imported project (godot --headless --path . --import, twice on a fresh checkout) and the
# Web export templates of the same Godot version. GODOT overrides the Godot binary.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
OUT_DIR="${1:-../spirit-bakery-builds}"
TAG="${BUILD_TAG:-$(date -u +%Y%m%d-%H%M%S)}"
COMMIT="$(git rev-parse --short HEAD 2>/dev/null || echo unknown)"

mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"
WEB_DIR="$OUT_DIR/web"
rm -rf "$WEB_DIR"
mkdir -p "$WEB_DIR"

"$GODOT" --headless --path . --export-release Web "$WEB_DIR/index.html"
# Godot can exit 0 after a failed export: check the files are really there.
for f in index.html index.js index.wasm index.pck; do
  [[ -s "$WEB_DIR/$f" ]] || { echo "BUILD_WEB: missing $f, export failed" >&2; exit 1; }
done
printf 'build %s\ncommit %s\n' "$TAG" "$COMMIT" > "$WEB_DIR/version.txt"

# The Card Lab (card list and balance page) is served next to the game, under cards/.
mkdir -p "$WEB_DIR/cards"
cp tools/card_lab/index.html tools/card_lab/score.js tools/card_lab/design.csv "$WEB_DIR/cards/"
"$GODOT" --headless --path . -s addons/card_importer/import_cards.gd -- --export="$WEB_DIR/cards/cards.json" || true  # checked below
[[ -s "$WEB_DIR/cards/cards.json" ]] || { echo "BUILD_WEB: the card export failed" >&2; exit 1; }

ZIP="$OUT_DIR/spirit-bakery-web-$TAG.zip"
(cd "$WEB_DIR" && zip -qr "$ZIP" .)
echo "BUILD_WEB: $WEB_DIR and $ZIP"
echo "BUILD_TAG=$TAG"
