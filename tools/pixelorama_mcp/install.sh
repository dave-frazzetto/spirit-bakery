#!/usr/bin/env bash
# Sets up the Pixelorama connector on this computer: every step that runs in a terminal, then prints the clicks left.
# Safe to run again. Claude may draw in the checkout it is run from.
# Usage: tools/pixelorama_mcp/install.sh        (GODOT=<path> if Godot is not in /Applications)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
export GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
SERVER="$HERE/server/index.mjs"
PIXELORAMA_VERSION="1.2.5"

fail() { echo "INSTALL_FAILED: $1" >&2; exit 1; }

echo "1/5 What it needs"
command -v node >/dev/null || fail "Node 20 or newer is missing (https://nodejs.org)"
[ "$(node -p 'parseInt(process.versions.node)')" -ge 20 ] || fail "Node is $(node --version), it must be 20 or newer"
[ -x "$GODOT" ] || fail "Godot is not at $GODOT: run again with GODOT=<path to the Godot program>"
plist="/Applications/Pixelorama.app/Contents/Info"
found="$(defaults read "$plist" CFBundleShortVersionString 2>/dev/null || true)"
if [ -z "$found" ]; then
	echo "    Pixelorama was not found in /Applications: check yourself that you have version $PIXELORAMA_VERSION"
elif [ "$found" != "$PIXELORAMA_VERSION" ]; then
	echo "    Pixelorama is $found, the connector is made for $PIXELORAMA_VERSION: it may not load"
fi

echo "2/5 Security check"
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
node "$HERE/tests/security_check.mjs" >"$log" 2>&1 || { cat "$log"; fail "the security check did not pass, nothing was set up"; }
grep -q "^SECURITY_CHECK_PASSED" "$log" || { cat "$log"; fail "the security check did not finish, nothing was set up"; }

echo "3/5 This computer's secret"
node "$HERE/setup.mjs" --project "$REPO"

echo "4/5 The Pixelorama extension"
"$HERE/build_extension.sh" >"$log" 2>&1 || { cat "$log"; fail "the extension was not built"; }
PCK="$(sed -n 's/^EXTENSION_PACKED //p' "$log")"

echo "5/5 Claude Code"
cd "$REPO"
if ! command -v claude >/dev/null; then
	echo "    The claude command was not found. Run this yourself, in $REPO:"
	echo "    claude mcp add --scope local pixelorama -- node \"$SERVER\""
elif claude mcp get pixelorama 2>/dev/null | grep -qF "$SERVER"; then
	echo "    Already registered"
else
	claude mcp remove --scope local pixelorama >/dev/null 2>&1 || true
	claude mcp add --scope local pixelorama -- node "$SERVER"
fi

cat <<TEXT

INSTALL_DONE. Left for you, by hand:
  1. Pixelorama: Edit > Preferences > Extensions > Add Extension, choose this file (keep its name), enable it:
     $PCK
  2. With Pixelorama open: node tools/pixelorama_mcp/tests/security_check.mjs --live
     It must end with SECURITY_CHECK_PASSED.
  3. Start a new Claude Code session in $REPO
TEXT
