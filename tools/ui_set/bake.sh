#!/bin/bash
# bake.sh: draws the pixel-art UI set, packs it and writes it into the project theme. No window. Ends with UI_SET_BAKED.
# Run it after changing a piece (assets/art/ui/set, assets/art/ui/icons), a familiar's colours or ui_set_baker.gd.
set -e
GODOT=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
cd "$(dirname "$0")/../.."
"$GODOT" --headless --path . -s tools/ui_set/draw_ui_set.gd 2>&1 | grep -E "UI_SET|owner's|SCRIPT ERROR"
"$GODOT" --headless --path . -s tools/ui_set/bake.gd -- atlas 2>&1 | grep UI_SET
"$GODOT" --headless --path . --import > /dev/null 2>&1
"$GODOT" --headless --path . -s tools/ui_set/bake.gd -- themes 2>&1 | grep UI_SET
"$GODOT" --headless --path . -s tools/text_style/bake.gd 2>&1 | grep TEXT_STYLE
