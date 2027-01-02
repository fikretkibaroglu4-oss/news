#!/usr/bin/env python3
"""selfcheck.py: do the tests notice failures? Controlled faults, no model needed.
1 ground scoring: every right law must pass, every copy with one planted fault must fail.
2 multiple choice sets (U, K, K2, E, L, ARG, AUD): what do lazy readers get (always the first, always the longest or shortest answer, always one direction)? If a lazy reader does well, the set measures the habit, not the understanding."""
import sys, json, copy, random; sys.path.insert(0, "."); sys.argv = ["x"]; import ground, importlib.util as u, final, context, context2, mech, pathlib
def load(n): q = u.spec_from_file_location("t_" + n, pathlib.Path(__file__).parent / f"tests/{n}.py"); m = u.module_from_spec(q); q.loader.exec_module(m); return m
ap, pl = load("apply"), load("play")
def faults(l):
    for k, v in l.items():
        x = copy.deepcopy(l)
        if k == "act": continue
        if k == "amount": x[k] = -v; yield "sign", x; x = copy.deepcopy(l); x[k] = v * 10; yield "ten times", x
        elif isinstance(v, int): x[k] = v + 1; yield k, x; x = copy.deepcopy(l); del x[k]; yield k + " lost", x
        elif k == "who":
            for f in v: x = copy.deepcopy(l); del x["who"][f]; yield "who lost " + f, x
            if "age" in v: x = copy.deepcopy(l); x["who"]["age"] = [v["age"][0] - 1, v["age"][1]]; yield "age off by one", x
            if "place" in v: x = copy.deepcopy(l); x["who"]["place"] = {"town": "country", "country": "town"}[v["place"]]; yield "place turned", x
        elif k == "only_if": x[k] = [[v[0][0], {"above": "below", "below": "above"}[v[0][1]], v[0][2]]]; yield "condition turned", x; x = copy.deepcopy(l); del x[k]; yield "condition lost", x
        elif k in ("unit", "on", "service", "what"): x[k] = "something else"; yield k, x
    x = copy.deepcopy(l); x["until"] = x.get("until", 0) + 12; yield "time added", x
sets = {"ground": ground.T.DEV + ground.T.C}
w = pathlib.Path("tests/wild.json"); sets |= {"wild": [(x["text"], x["laws"]) for x in json.load(open(w))]} if w.exists() else {}
for n, C in sets.items():
    N = M = 0
    for t, g in C:
        assert ground.norm(g) == ground.norm(copy.deepcopy(g)), t
        for i, l in enumerate(g):
            for why, x in faults(l):
                N += 1; y = copy.deepcopy(g); y[i] = x
                if ground.norm(y) == ground.norm(g): M += 1; print("  NOT NOTICED", n, why, l)
        if g: N += 1; M += ground.norm(g[:-1]) == ground.norm(g)
    print(n, "planted faults", N, "not noticed", M)
def lazy(name, Q):    # Q: [(options, right)]
    k = len(Q); print(f"{name:5s} {k:4d} questions | always longest {sum(max(range(len(o)), key=lambda i: len(o[i])) == r for o, r in Q)} | always shortest {sum(min(range(len(o)), key=lambda i: len(o[i])) == r for o, r in Q)} | chance {sum(1 / len(o) for o, r in Q):.0f}")
lazy("U", [(q[1:], 0) for c in final.C for q in c[5]])
for n, K in (("K", context.K), ("K2", context2.K)): lazy(n, [(o, x[1]) for d, q, o, a, b in K for x in (a, b)]); print("      a reader who ignores the country gets 0 pairs by construction:", all(a[1] != b[1] for *_, a, b in K))
lazy("ARG", [(o, r) for c, t, o, r in pl.ARG]); lazy("AUD", [(pl.T.OPT if hasattr(pl, "T") else pl.OPT, r) for d, *P in pl.AUD for w, r in P])
up = [x[4] for x in mech.C]; print("E     activities", len(up), {k: up.count(k) for k in (1, -1, 0)}, "-> always 'rises'", up.count(1))
a = [x for l, cs in ap.C for q, x in cs]; print("L     cases", len(a), {k: a.count(k) for k in "yns"}, "-> always 'no'", a.count("n"))
