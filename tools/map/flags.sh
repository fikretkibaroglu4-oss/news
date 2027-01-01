#!/usr/bin/env bash
# flag-icons (MIT, github.com/lipis/flag-icons) -> game/assets/flags.{png,json}
set -euo pipefail
cd "$(dirname "$0")"; F=../cache/flags; mkdir -p $F
[ -d $F/package ] || (cd $F && npm pack flag-icons@7.10.0 --silent >/dev/null && tar xzf flag-icons-7.10.0.tgz)
# Two-letter codes come with the World Bank's country list; the three it lacks or writes its own way are ISO 3166's, and XK, in common use for Kosovo.
python3 -I - $F/codes.json <<'P'
import json, runpy, io, contextlib, sys
with contextlib.redirect_stdout(io.StringIO()): g = runpy.run_path("../data/build.py")
m = {v: k for k, v in g["ISO2"].items() if len(k) == 2}; m.update(PSE="PS", SSD="SS", XKX="XK", TWN="TW")
json.dump({k: m[k] for k in json.load(open("../../game/data/countries.json"))["countries"]}, open(sys.argv[1], "w"))
P
node flags.js $F/package $F/codes.json ../../game/assets
cp $F/package/LICENSE ../../game/assets/flag-icons-LICENSE.txt
