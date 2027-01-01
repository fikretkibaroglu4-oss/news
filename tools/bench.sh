#!/bin/sh
# Prints timings for the engine and the screens (software rendering here, so compare runs, not machines).
cd "$(dirname "$0")/../game" && timeout 55 xvfb-run -a -s "-screen 0 1600x1000x24" godot --path . -s res://tests/bench.gd 2>&1 | grep -E 'BENCH|ERROR'
