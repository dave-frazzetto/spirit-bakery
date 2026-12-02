#!/usr/bin/env bash
# Runs the GUT tests headless. Exit code is non-zero on any failure. Requires an imported project (godot --headless --import).
#
#   tests/run_tests.sh                       fast: unit tests only (node-free rules and data invariants), a few seconds
#   tests/run_tests.sh full                  everything: unit + integration (scenes, playthroughs, no-soft-lock);
#                                            run once before merging a PR
#   tests/run_tests.sh -gselect=test_combat  a subset, searched in every test folder
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"

FULL=0
PASS=()
for arg in "$@"; do
  if [[ "$arg" == "full" ]]; then FULL=1; else PASS+=("$arg"); fi
done
set -- "${PASS[@]+"${PASS[@]}"}"
ARGS=()
if [[ $FULL == 0 && " $* " != *" -gselect="* && " $* " != *" -gdir="* && " $* " != *" -gtest="* ]]; then
  ARGS+=("-gdir=res://tests/unit")  # overrides the folders in .gutconfig.json
fi

LOG="$(mktemp "${TMPDIR:-/tmp}/gut_log.XXXXXX")"  # portable: macOS and GNU mktemp
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json "${ARGS[@]+"${ARGS[@]}"}" "$@" 2>&1 | tee "$LOG"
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
