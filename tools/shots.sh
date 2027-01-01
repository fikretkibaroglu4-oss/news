#!/usr/bin/env bash
# tools/shots.sh OUTDIR [office|globe|edge|depth|advisor] [fixture]   Screenshots of the real screens. A script that does not compile stops it at once.
out=$(realpath -m "$1"); mkdir -p "$out"; shift
cd "$(dirname "$0")/../game" || exit 1
case "$1" in office|globe|edge|depth|advisor) set_="shots_$1"; shift;; *) set_=shots;; esac
bad=$(timeout 60 "${GODOT:-godot}" --headless --path . --import 2>&1 | grep -A1 'SCRIPT ERROR' | head -12); [ -z "$bad" ] || { echo "$bad"; exit 1; }
timeout 170 xvfb-run -a -s "-screen 0 1600x1000x24" "${GODOT:-godot}" --path . --fixed-fps 60 -s "res://tests/$set_.gd" -- "$out" "$@" 2>&1 | grep -E -A3 'SCRIPT|res://' | head -20
ls "$out"/*.png >/dev/null
