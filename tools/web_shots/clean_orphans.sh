#!/bin/bash
# clean_orphans.sh [--dry-run]: stops headless Chromes left behind by run.mjs scripts that died, and deletes their profiles.
# Stops one only if it is headless with a wl- temporary profile, its parent is gone (parent process 1) and nothing is
# connected to its control port. A run in progress and the owner's own Chrome never match.
DRY=$1; found=0
while read -r pid ppid cmd; do
  [ "$ppid" = 1 ] || continue
  [[ $cmd == "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome --headless=new "* ]] || continue
  [[ $cmd =~ --remote-debugging-port=([0-9]+)\ --user-data-dir=(/[^\ ]*/wl-[A-Za-z0-9]{6})\  ]] || continue
  port=${BASH_REMATCH[1]}; prof=${BASH_REMATCH[2]}
  if lsof -nP -a -p "$pid" -iTCP:"$port" -sTCP:ESTABLISHED >/dev/null 2>&1; then echo "in use, left alone: $pid"; continue; fi
  found=1
  if [ "$DRY" = --dry-run ]; then echo "would stop $pid ($prof)"; continue; fi
  kill "$pid" 2>/dev/null
  for _ in {1..20}; do kill -0 "$pid" 2>/dev/null || break; sleep 0.25; done
  if kill -0 "$pid" 2>/dev/null; then echo "did not stop: $pid"; continue; fi
  rm -rf "$prof"; echo "stopped orphaned Chrome $pid"
done < <(ps -axww -o pid=,ppid=,command=)
[ $found = 1 ] || echo "no orphaned Chromes"
