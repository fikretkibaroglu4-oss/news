#!/bin/sh
# Runs every engine test, each group in its own process. Exits 1 if any fails.
cd "$(dirname "$0")/../game" || exit 1
names=$(grep -oE '^func test_\w+' tests/run.gd | sed 's/func test_//')
heavy="every_country_plays_1 every_country_plays_2 every_country_plays_3 every_country_plays_4 all_content_runs long_runs_stay_sane policies_do_what_they_say"
light=$(for n in $names; do case " $heavy " in *" $n "*) ;; *) printf '%s ' "$n";; esac; done)
out=$(mktemp -d)
for n in $heavy; do timeout 100 godot --headless --path . -s res://tests/run.gd -- "$n" > "$out/$n" 2>&1 & done
timeout 100 godot --headless --path . -s res://tests/run.gd -- $light > "$out/light" 2>&1 &
timeout 100 godot --headless --path . -s res://tests/ui.gd > "$out/ui" 2>&1 &
wait
grep -hE '✗|^PASS|^FAIL|SCRIPT ERROR' "$out"/*
ran=$(grep -hcE '^(PASS|FAIL) ' "$out"/* | awk '{s+=$1} END {print s}')
cat "$out"/* | awk '/checks, .* failures/ {c+=$1; f+=$3} END {print c " checks, " f " failures"}'
echo "$((ran - 1)) of $(echo "$names" | wc -l) engine tests and 1 screen test ran"
! grep -qE '^FAIL|SCRIPT ERROR' "$out"/* && [ "$ran" -eq "$(($(echo "$names" | wc -l) + 1))" ]
