#!/usr/bin/env python3
"""accepted.py RESULT...: answers the checks let pass and nobody has judged yet, without model names. The checks look for words, so they miss turned-around meanings."""
import json, sys, random
import score_lib as sl
v = json.load(open("results/verdicts.json")); out = {}
for f in sys.argv[1:]:
    r = json.load(open(f))
    for part, cs, ok in (("X", sl.X, sl.xok), ("N", sl.N, sl.nok)):
        for c, x in zip(cs, r.get(part, [])):
            o = sl.js(x[1]); k = sl.key(part, x[0], x[1])
            if "kind" in c or k in v or not ok(c, o): continue
            out[k] = (x[0][:75], " ; ".join(" ".join("%s=%s" % (p, q) for p, q in y.items() if q) for y in o["measures"]) if part == "X" else "%s we=%s they=%s" % (o["move"], o.get("we"), o.get("they")))
for k in sorted(out, key=lambda k: out[k][0]): print(k, "|", *out[k])
