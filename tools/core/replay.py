#!/usr/bin/env python3
"""The same core started in 2000, beside two plain rules, on countries left out of every estimate. replay.py FOLDER (rep0..3.json from survey.gd, fold0..3.json from fit.py)"""
import json, math, sys
import numpy as np
import fit
from panel import RAW, at, to_z
S = sys.argv[1]; END = 2019; rng = np.random.default_rng(3); run = {}; fold_of = {}
for k in range(4):
    d = json.load(open(f"{S}/rep{k}.json")); K = {n: i for i, n in enumerate(d["keys"])}
    for c in json.load(open(f"{S}/fold{k}.json"))["left_out"]:
        if c in d["lands"]: run[c] = np.array(d["lands"][c], float); fold_of[c] = k
inc = {c: fit.income(c, 2000) for c in run}
def real(name, c, y):
    if name == "growth a head": a, b = at("gdp_real", c, y), at("pop", c, y); return math.log(a / b) if a and b else None
    if name == "debt": v = at("imf_GGXWDG_NGDP", c, y); return None if v is None else v / 100
    if name == "people": v = at("pop", c, y); return math.log(v) if v else None
    if name == "schooling": return at("attained", c, y)
    return fit.SERIES[name](c, y)
LV = {"births": "births", "child_deaths": "child_deaths", "adult_deaths": "adult_deaths", "water": "water", "power": "power", "homicides": "homicides", "road_deaths": "road_deaths", "attendance": "attendance"}
def model(name, c):
    r = run[c]; a, b = r[0], r[END - 2000]; v = lambda q, n: q[K[n]]
    if name == "growth a head": return math.log(v(b, "output") / v(b, "pop") / (v(a, "output") / v(a, "pop")))
    if name == "debt": return v(b, "debt") - v(a, "debt")
    if name == "people": return math.log(v(b, "pop") / v(a, "pop"))
    if name in LV: f = (lambda q: math.log(q)) if name == "adult_deaths" else (lambda q: to_z(name, q)); return f(v(b, name)) - f(v(a, name))
    return v(b, name) - v(a, name)
print("2000 to %d, each country judged with sizes estimated without it. Error = root mean square of the change over the whole span; 90 percent intervals by drawing countries again" % END)
print("%-14s %4s %9s | %8s %8s %8s | %22s %22s" % ("", "n", "real sd", "core", "trend", "catch up", "core / trend", "core / catching up"))
for name in ["people", "births", "child_deaths", "adult_deaths", "water", "power", "attendance", "homicides", "road_deaths", "integrity", "order", "growth a head", "debt"]:
    rows = []
    for c in run:
        a, b = real(name, c, 2000), real(name, c, END)
        if a is not None and b is not None and inc[c] is not None: rows.append((c, a, b - a, inc[c]))
    if len(rows) < 30: print("%-14s %4d too few" % (name, len(rows))); continue
    e = []
    for k in range(4):
        tr = np.array([[1, r[1], r[3], r[2]] for r in rows if fold_of[r[0]] != k]); beta = np.linalg.lstsq(tr[:, :3], tr[:, 3], rcond=None)[0]; m = np.median(tr[:, 3]) if name in ("debt", "growth a head") else tr[:, 3].mean()
        for c, a, d, i in rows:
            if fold_of[c] == k: e.append((model(name, c) - d, m - d, float(np.dot([1, a, i], beta)) - d, d, model(name, c)))
    E = np.array(e); rms = lambda M: np.sqrt((M[:, :3] ** 2).mean(0)); r = rms(E); B = np.array([rms(E[rng.integers(0, len(E), len(E))]) for _ in range(1000)]); ci = lambda j: "%.2f [%.2f, %.2f]" % (r[0] / r[j], *np.percentile(B[:, 0] / B[:, j], [5, 95]))
    print("%-14s %4d %9.3f | %8.3f %8.3f %8.3f | %22s %22s | mean change real %.3f core %.3f, correlation %.2f" % (name, len(E), E[:, 3].std(), *r, ci(1), ci(2), E[:, 3].mean(), E[:, 4].mean(), np.corrcoef(E[:, 3], E[:, 4])[0, 1]))
failed = [c for c in run if (run[c][:20, K["talks"]] > 0).any()]; print("states that failed to pay by 2019 in the core (no luck, laws of 2000):", len(failed), " ".join(sorted(failed)))
if "-v" in sys.argv:
    for name in ("debt", "growth a head"):
        e = [(model(name, c) - (real(name, c, END) - real(name, c, 2000)), c, real(name, c, 2000), real(name, c, END), model(name, c)) for c in run if real(name, c, END) is not None and real(name, c, 2000) is not None]
        print(name, "| largest errors: country, real 2000, real %d, change in the core" % END); [print("  %s %8.2f %8.2f %8.2f" % q[1:]) for q in sorted(e, key=lambda q: -abs(q[0]))[:16]]
