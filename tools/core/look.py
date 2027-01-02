#!/usr/bin/env python3
"""Reads what game/core/checks/survey.gd wrote and sets it beside what was seen in the world. look.py FILE [COUNTRY ...]"""
import json, math, sys
import numpy as np
from panel import RAW, at
d = json.load(open(sys.argv[1])); K = {k: i for i, k in enumerate(d["keys"])}; L = {c: np.array(v, float) for c, v in d["lands"].items()}
ids = list(L); A = np.array([L[c] for c in ids]); Y = A.shape[1] - 1; g = lambda k: A[:, :, K[k]]
q = lambda v: " ".join("%7.2f" % x for x in np.percentile(v, [1, 10, 25, 50, 75, 90, 99]))
if len(sys.argv) > 2:
    for c in sys.argv[2:]:
        for y in (0, 1, 2, 5, 10, 20, 30, 45, 60):
            if y <= Y: print(c, y, " ".join("%s %.4g" % (k, L[c][y][i]) for k, i in K.items()))
    sys.exit()
print("percentiles                       1      10      25      50      75      90      99")
ph = np.log(g("output") / g("pop"))
for a, b in ((0, 1), (1, 3), (0, 10), (0, 30), (30, Y), (0, Y)):
    if a < b <= Y: v = (ph[:, b] - ph[:, a]) / (b - a) * 100; print("growth a head %2d-%2d          %s  mean %.2f sd %.2f" % (a, b, q(v), v.mean(), v.std()))
ann = np.diff(ph, axis=1) * 100; print("sd of yearly growth            %s" % q(ann.std(1))); print("worst year                     %s" % q(ann.min(1)))
def seen(T0, T1):
    v = [math.log(at("gdp_real", c, T1) / at("pop", c, T1) / (at("gdp_real", c, T0) / at("pop", c, T0))) / (T1 - T0) * 100 for c in RAW["pop"] if at("gdp_real", c, T1) and at("gdp_real", c, T0)]; return v
v = seen(1990, 2019); print("  seen, growth 1990-2019       %s  mean %.2f sd %.2f" % (q(v), np.mean(v), np.std(v)))
v = seen(2009, 2019); print("  seen, growth 2009-2019       %s  mean %.2f sd %.2f" % (q(v), np.mean(v), np.std(v)))
print("slope of growth 0-%d on log income: %.2f" % (min(30, Y), np.polyfit(ph[:, 0], (ph[:, min(30, Y)] - ph[:, 0]) / min(30, Y) * 100, 1)[0]))
for k, s in (("births", 1), ("child_deaths", 1), ("adult_deaths", 1), ("debt", 100), ("limit", 100), ("taken", 100), ("spent", 100), ("gap", 100), ("price", 100), ("jobless", 100), ("gini", 100), ("trade", 100), ("invest", 100), ("living", 100), ("school", 1), ("old", 100), ("reach", 100), ("order", 1), ("integrity", 1), ("knowhow", 1), ("homicides", 1), ("learning", 1), ("moved", 1000), ("poor", 100)):
    for y in (0, 2, 10, 30, Y):
        if y <= Y: print("%-14s year %2d          %s" % (k if y == 0 else "", y, q(g(k)[:, y] * s)))
print("people, millions:", " ".join("%d: %.0f" % (y, g("pop")[:, y].sum() / 1e6) for y in (0, 10, 24, 34, 60) if y <= Y), "| UN 2026 8300, 2036 8884, 2050 9664, 2060 9966, 2086 10290")
broke = {c: [y for y in range(1, Y + 1) if L[c][y][K["talks"]] > 0 and L[c][y - 1][K["talks"]] == 0] for c in ids}
print("countries that failed to pay:", sum(bool(v) for v in broke.values()), "| per country and year %.3f" % (sum(len(v) for v in broke.values()) / len(ids) / Y), "| first ten years:", [c for c in ids if broke[c] and broke[c][0] <= 10])
