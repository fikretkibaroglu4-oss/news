#!/usr/bin/env python3
"""judge.py RESULT...: answers the checks refused and nobody has judged yet, without saying which model wrote them. Add the right ones to results/verdicts.json as 1, the others to results/judged.txt."""
import json, sys, random, pathlib
import score_lib as sl
v = json.load(open("results/verdicts.json")); p = pathlib.Path("results/judged.txt"); seen = set(p.read_text().split()) if p.exists() else set(); out = {}
for f in sys.argv[1:]:
    r = json.load(open(f))
    for part, cs, ok in (("X", sl.X, sl.xok), ("N", sl.N, sl.nok)):
        for c, x in zip(cs, r.get(part, [])):
            k = sl.key(part, x[0], x[1]); o = sl.js(x[1])
            if ok(c, o) or k in v or k in seen: continue
            t = json.dumps({a: ([{p: q for p, q in y.items() if q} if isinstance(y, dict) else y for y in b] if isinstance(b, list) else b) for a, b in o.items()} if isinstance(o, dict) else x[1][:150], ensure_ascii=False)
            out[k] = (x[0][:90], t[:300])
ks = sorted(out, key=lambda k: out[k][0])
for k in ks: print(k, *out[k], sep=" | ")
p.write_text("\n".join(sorted(seen | set(ks))) + "\n")
