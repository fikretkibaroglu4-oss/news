#!/usr/bin/env bash
# tools/shots.sh OUTDIR [fixture]   Checks that scripts compile first, so a typo fails at once.
cd "$(dirname "$0")/../game"; mkdir -p "$1"
bad=$(timeout 40 godot --headless --path . --import 2>&1 | grep -A1 'SCRIPT ERROR' | head -12); [ -z "$bad" ] || { echo "$bad"; exit 1; }
timeout 55 xvfb-run -a -s "-screen 0 1600x1000x24" godot --path . --fixed-fps 60 -s res://tests/shots.gd -- "$@" 2>&1 | grep -E -A3 'SCRIPT|res://' | head -20
exit 0
