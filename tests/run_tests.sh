#!/usr/bin/env bash
# Runs all GUT tests headless. Usage: tests/run_tests.sh [extra gut args, e.g. -gselect=test_combat]
# Exit code is non-zero on any failure. Requires an imported project (godot --headless --import).
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
LOG="$(mktemp -t gut_log)"
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json "$@" 2>&1 | tee "$LOG"
STATUS=${PIPESTATUS[0]}
# A run that ends without GUT's summary is not a pass.
if ! grep -q "Totals" "$LOG"; then
  echo "RUN_TESTS: no GUT summary found - treating as failure" >&2
  STATUS=1
fi
# Script errors in the log count as failures too.
if grep -E "SCRIPT ERROR|Parse Error|Invalid call|Invalid access" "$LOG" | grep -v "addons/gut" >/dev/null; then
  echo "RUN_TESTS: script errors found in log" >&2
  STATUS=1
fi
rm -f "$LOG"
exit $STATUS
