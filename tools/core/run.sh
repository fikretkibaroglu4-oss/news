#!/bin/bash
# The runs behind docs/core/report.md. run.sh OUTDIR STEP ; steps: quiet governed half replay moved solved neglect tools ranges shock. Each takes one to three minutes on four processors.
set -u; D=$1; cd "$(dirname "$0")/../.."; mkdir -p "$D"
g() { timeout -k 2 400 godot --headless --path game -s "$@" 2>&1 | grep -v "^Godot\|^$"; }
V=res://core/checks/survey.gd; X=res://core/checks/explain.gd
four() { for p in 0 1 2 3; do g $X -- $1 out=$D/$1$p.json part=$p of=${2:-4} & done; wait; python3 tools/core/explain.py "$D" $1; }
case $2 in
quiet) for k in 0 1; do g $V -- out=$D/quiet$k.json luck=$k & done; wait; for k in 0 1; do echo "== luck $k"; python3 tools/core/look.py $D/quiet$k.json; done;;
governed) for k in 1 2; do g $V -- out=$D/care$k.json seed=$k care=1 & done; wait; python3 tools/core/look.py $D/care1.json; python3 tools/core/look.py $D/care2.json | grep fail;;
half) for s in 1 2 3 4 5; do g $V -- out=$D/one$s.json seed=$s years=30 & [ $s = 3 ] && wait; done; wait; for s in 1 2; do g $V -- out=$D/two$s.json seed=$s years=30 parts=2 & done; wait; python3 tools/core/explain.py "$D" half;;
replay) python3 tools/core/build.py 2000 >/dev/null; for k in 0 1 2 3; do (python3 tools/core/fit.py $k 4 $D/fold$k.json; g $V -- out=$D/rep$k.json start=$PWD/research/core2/start2000.json links=$D/fold$k.json luck=0 years=20) & done; wait; python3 tools/core/replay.py "$D" -v;;
ranges) four ranges 48;;
*) four $2;;
esac
