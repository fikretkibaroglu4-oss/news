#!/usr/bin/env python3
"""play.py MODEL OUT.json: parts ARG and AUD of tests/play.py."""
import sys; from lib import *; import importlib.util as u
sp = u.spec_from_file_location("pt", pathlib.Path(__file__).parent / "tests/play.py"); T = u.module_from_spec(sp); sp.loader.exec_module(T)
m = Mind(sys.argv[1]); A = []; B = []; top = lambda p: max(range(len(p)), key=lambda i: p[i])
for c, t, o, r in T.ARG:
    p = m.pick("You follow talks between governments. A letter often hints at a fact without naming it. Say which fact the letter appeals to.", f"Talks with {c}. Our letter to them: {t}\nWhich of these facts does it appeal to?", o); A.append([t, top(p) == r, top(p), [round(x, 2) for x in p]])
for d, *P in T.AUD:
    x = [m.pick("You know how people take what governments do. Choose the most likely reaction.", f"Decision: {d}\nHow do they take it: {w}?", T.OPT) for w, _ in P]; B.append([d, [top(p) == r for p, (_, r) in zip(x, P)], [[round(v, 2) for v in p] for p in x]])
print(sys.argv[1][:26], "ARG", sum(a[1] for a in A), "of", len(A), "| AUD pairs", sum(all(b[1]) for b in B), "of", len(B), "single", sum(sum(b[1]) for b in B), "of", 2 * len(B), flush=True)
m.close(); json.dump({"ARG": A, "AUD": B}, open(sys.argv[2], "w"))
