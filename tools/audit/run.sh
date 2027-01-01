#!/bin/bash
# tools/audit/run.sh setup           builds clean copies of versions A, B and C under $WORK (default /tmp/audit)
# tools/audit/run.sh A|B|C MODE ...  runs one measurement in that version
# Nothing in the checkout is changed.
set -e
here=$(cd "$(dirname "$0")" && pwd); repo=$(git -C "$here" rev-parse --show-toplevel); work=${WORK:-/tmp/audit}; godot=${GODOT:-godot}
if [ "$1" = setup ]; then
	mkdir -p "$work"
	for v in A:9f88884 B:d18a350 C:d18a350; do
		to=$work/${v%%:*}
		[ -d "$to" ] && continue
		mkdir "$to" && git -C "$repo" archive "${v##*:}" | tar -x -C "$to"
		[ "${v%%:*}" = C ] && (cd "$to" && git init -q && git apply --whitespace=nowarn "$here/stage1-uncommitted.patch" && rm -rf .git)
		cp "$here"/probe*.gd "$to/game/tests/"
		timeout 600 "$godot" --headless --path "$to/game" --import >/dev/null 2>&1 || true
		echo "ready: $to"
	done
	exit
fi
to=$work/$1; mode=$2; shift 2
for file in probe.gd probe2.gd probe3.gd; do grep -q "^func $mode(" "$here/$file" && break; done
"$godot" --headless --path "$to/game" -s res://tests/$file -- "$mode" "$@" 2>&1 | grep -E "^[A-Z]+[: ]" | grep -vE "^(WARNING|ERROR|SCRIPT)"
