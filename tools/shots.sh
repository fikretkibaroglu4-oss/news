#!/usr/bin/env bash
# tools/shots.sh OUTDIR [fixture]
cd "$(dirname "$0")/../game"; mkdir -p "$1"
timeout 100 xvfb-run -a -s "-screen 0 1600x1000x24" godot --path . --fixed-fps 60 -s res://tests/shots.gd -- "$@" 2>&1 | grep -E -A3 'SCRIPT|res://' | head -20
