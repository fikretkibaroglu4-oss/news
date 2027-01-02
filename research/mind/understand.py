#!/usr/bin/env python3
"""understand.py MODEL OUT.json [dev|final|context ...]: parts U and K of CRITERIA.md. No form, no generated text: the chance of each answer, place averaged out."""
import sys, json, time
from lib import *
import dev, final, context
m = Mind(sys.argv[1]); out = {"model": sys.argv[1]}; t0 = time.time()
SY = "You serve a head of government. You read what they say or write, and answer a question about it by choosing the right answer."
for part in sys.argv[3:]:
    R = []
    if part == "context":
        for d, q, o, a, b in context.K:
            x = [m.pick("You advise a head of government. Think of the country described, not of countries in general. Choose the right answer.", f"The country: {f[0]}\nDecision: {d}\nQuestion: {q}", o) for f in (a, b)]
            R.append([d, [max(range(4), key=lambda i: p[i]) == f[1] for p, f in zip(x, (a, b))], [[round(v, 2) for v in p] for p in x]])
        print(out["model"][:28], "K pairs", sum(all(r[1]) for r in R), "of", len(R), "| single", sum(sum(r[1]) for r in R), "of", 2 * len(R), flush=True)
    else:
        only = os.environ.get("ONLY")
        for i, kind, ctx, t, gold, Q in {"dev": dev, "final": final}[part].C:
            if only and kind != only: continue
            u = framed((i, kind, ctx, t)) if not os.environ.get('BLIND') else 'The message is lost. Guess what it most likely said.'    # control: how much of the score can be guessed from the questions alone?
            P = [m.pick(SY, u + "\nQuestion: " + q[0], q[1:]) for q in Q]
            R.append([i, kind, [p[0] == max(p) for p in P], [round(p[0], 2) for p in P], [[round(x, 2) for x in p] for p in P]])
        by = {}
        for r in R: by.setdefault(r[1], []).append(all(r[2]))
        print(out["model"][:28], "U", part, sum(all(r[2]) for r in R), "of", len(R), "| single", sum(sum(r[2]) for r in R), "of", 3 * len(R), "|", {k: f"{sum(v)}/{len(v)}" for k, v in by.items()}, "| %.0f s" % (time.time() - t0), flush=True)
    out[part] = R
out["pss_mb"] = m.pss(); m.close(); json.dump(out, open(sys.argv[2], "w"))
