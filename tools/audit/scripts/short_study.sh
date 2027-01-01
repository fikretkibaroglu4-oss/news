#!/bin/bash
# w.sh YEARS SEED "style ID" ...   short runs on the working tree with causes
Y=$1; N=$2; shift 2; W=/tmp/claude-0/s/910659701229/scratchpad/w; rm -rf $W; mkdir -p $W; cd /home/user/news/game
printf '%s\n' "$@" | Y=$Y N=$N W=$W xargs -P4 -I{} bash -c 'set -- {}; XDG_DATA_HOME=$W/h$1$2 timeout 110 godot --headless --path . -s res://tests/study.gd -- $1 $2 $Y $N > $W/$1$2.txt 2>&1'
for j in "$@"; do f=$W/${j/ /}.txt; echo "== $j      growth infl jobless balance debt approval order honesty won lost fell"; grep "SCRIPT ERR" $f | head -3; grep ROW $f | python3 -c "
import sys,json
for l in sys.stdin:
    r=json.loads(l[4:]); print('  ',r['year'],*['%6.1f'%r[k] for k in('growth','inflation','unemployment','balance','debt','approval','stability','integrity')],r['won'],r['lost'],r['fell'])"; grep WHY $f | cut -c1-${C:-480}; done
