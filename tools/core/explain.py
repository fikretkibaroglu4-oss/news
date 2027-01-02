#!/usr/bin/env python3
"""Tables from what game/core/checks/explain.gd wrote: explain.py FOLDER GROUP"""
import glob, json, math, sys
import numpy as np
from panel import ROOT
def load(folder, group):
    lands = {}; d = None
    for f in sorted(glob.glob(f"{folder}/{group}[0-9].json")): d = json.load(open(f)); lands.update(d["lands"])
    return d["names"], d["keys"], lands
q = lambda v, n=2: " ".join(f"{x:8.{n}f}" for x in np.percentile(np.array(v, float), [5, 25, 50, 75, 95]))
spec = json.loads((ROOT / "game/core/data/links.json").read_text()); LINKS = spec["links"]; CONDS = list(spec["conditions"])


def moved(C, K, L):
    """Does each condition push what its links say, and does it reach people or the state's money?"""
    k = {n: i for i, n in enumerate(C + K)}; wrong = []; quiet = {}; print("moved by a tenth of the way to the best tenth, 20 years later, median of countries: children under 15 saved a year per million | deaths % | people % | output % | living % | debt, points")
    for i, c in enumerate(C):
        rows = []
        for id, r in L.items():
            base = np.array(r[0]); 
            for way in (0, 1):
                d, a = r[1 + 2 * i + way]; a = np.array(a); e = a - base
                for l in LINKS:      # only what comes straight from this condition and is not overlaid: after one year
                    if l["from"] == c and np.sign(e[0][k[l["to"]]]) != np.sign(l["fit"] * d): wrong.append((id, c, l["to"], "up" if way == 0 else "down"))
                if way == 0:
                    b = base[2]; x = a[2]; y = [(x[k["died"]] / b[k["died"]] - 1) * 100, (x[k["pop"]] / b[k["pop"]] - 1) * 100, (x[k["output"]] / b[k["output"]] - 1) * 100, (x[k["living"]] / x[k["pop"]] / (b[k["living"]] / b[k["pop"]]) - 1) * 100, (x[k["debt"]] / x[k["output"]] - b[k["debt"]] / b[k["output"]]) * 100]; rows.append(y)
                    if max(abs(v) for v in y) < 0.001: quiet.setdefault(c, []).append(id)
        print("%-13s" % c, " | ".join("%7.3f" % np.median([r[j] for r in rows]) for j in range(5)))
    print("links that did not push the way they say after a year:", len(wrong), wrong[:8]); print("conditions that reach neither people nor money within 20 years:", {c: len(v) for c, v in quiet.items()} or "none")


def solved(C, K, L):
    k = {n: i for i, n in enumerate(C + K)}; print("all conditions at the level of the best tenth, difference in %; percentiles 5 25 50 75 95")
    for y, t in enumerate((1, 5, 15, 30)):
        f = lambda n, per=None: [((r[1][y][k[n]] / (r[1][y][k[per]] if per else 1)) / (r[0][y][k[n]] / (r[0][y][k[per]] if per else 1)) - 1) * 100 for r in L.values()]
        for name, v in (("people", f("pop")), ("workers", f("workers")), ("output a head", f("output", "pop")), ("living a head", f("living", "pop"))): print("year %2d %-15s" % (t, name), q(v, 1))
        v = [100 * (r[1][y][k["debt"]] / r[1][y][k["output"]] - r[0][y][k["debt"]] / r[0][y][k["output"]]) for r in L.values()]; print("year %2d %-15s" % (t, "debt, points"), q(v, 1), " higher in %d of %d" % (sum(x > 0 for x in v), len(v)))
        v = [100 * (r[1][y][k["pensions"]] / r[1][y][k["output"]] - r[0][y][k["pensions"]] / r[0][y][k["output"]]) for r in L.values()]; print("year %2d %-15s" % (t, "pensions so far"), q(v, 1))


def neglect(C, K, L):
    k = {n: i for i, n in enumerate(C + K)}; years = [1, 2, 5, 10, 20, 21, 22, 25, 30, 40]; print("30 percent less for health, schools, safety, roads during 20 years, then as before; median difference in % (conditions: log or log-odds x 100)")
    print("%-16s" % "year", " ".join("%7d" % y for y in years))
    for n in ["staff health", "staff schools", "staff safety", "built schools", "roads", "child_deaths", "adult_deaths", "homicides", "learning", "attendance", "water", "order", "output"]:
        v = []
        for y in range(len(years)): v.append(np.median([(r[1][y][k[n]] - r[0][y][k[n]]) * 100 if n in C else (r[1][y][k[n]] / max(1e-9, r[0][y][k[n]]) - 1) * 100 for r in L.values()]))
        print("%-16s" % n, " ".join("%7.2f" % x for x in v))
    print("%-16s" % "debt, points", " ".join("%7.2f" % np.median([100 * (r[1][y][k["debt"]] / r[1][y][k["output"]] - r[0][y][k["debt"]] / r[0][y][k["output"]]) for r in L.values()]) for y in range(len(years))))


def tools(C, K, L):
    k = {n: i for i, n in enumerate(C + K)}; n = len(next(iter(L.values()))) - 2; rank = lambda v: np.argsort(np.argsort(v)); cor = lambda a, b: float(np.corrcoef(rank(a), rank(b))[0, 1]) if np.std(a) > 0 and np.std(b) > 0 else float("nan")
    print("each tool 20 years; percentiles 5 25 50 75 95 of countries")
    for t in range(n):
        name = next(iter(L.values()))[1 + t][0]; ids = [c for c, r in L.items() if not r[1 + t][1]]; print("==", name, "- carried out in", len(ids), "countries")
        g = lambda key, y, kind="%": [((L[c][1 + t][4][y][k[key]] / max(1e-12, L[c][0][y][k[key]]) - 1) if kind == "%" else L[c][1 + t][4][y][k[key]] - L[c][0][y][k[key]]) * 100 for c in ids]
        pd = lambda y: [(L[c][1 + t][4][y][k["debt"]] / L[c][1 + t][4][y][k["output"]] - L[c][0][y][k["debt"]] / L[c][0][y][k["output"]]) * 100 for c in ids]
        cd = lambda y: [(math.exp(L[c][1 + t][4][y][0]) - math.exp(L[c][0][y][0])) * L[c][-1][0] for c in ids]
        show = {"health staff": [("staff, year 3 %", g("staff health", 1)), ("staff, year 20 %", g("staff health", 3)), ("child deaths per 1000, year 10", cd(2)), ("debt, points, year 10", pd(2))],
                "teachers": [("staff, year 3 %", g("staff schools", 1)), ("attendance x100, year 10", g("attendance", 2, "d")), ("learning x100, year 10", g("learning", 2, "d")), ("output %, year 3", g("output", 1)), ("output %, year 20", g("output", 3)), ("debt, points, year 10", pd(2))],
                "cash for the poor": [("poor, points, year 3", g("poor", 1, "d")), ("child deaths per 1000, year 10", cd(2)), ("debt, points, year 10", pd(2))],
                "tax on tobacco": [("smokers %, year 3", g("habit", 1)), ("adult deaths x100, year 1", g("adult_deaths", 0, "d")), ("adult deaths x100, year 20", g("adult_deaths", 3, "d")), ("debt, points, year 10", pd(2))],
                "ban on tobacco": [("smokers %, year 3", g("habit", 1)), ("adult deaths x100, year 20", g("adult_deaths", 3, "d")), ("debt, points, year 10", pd(2))],
                "roads": [("output %, year 1", g("output", 0)), ("output %, year 20", g("output", 3)), ("water x100, year 10", g("water", 2, "d")), ("debt, points, year 10", pd(2))]}[name]
        for label, v in show: print("  %-32s" % label, q(v))
        a = {"health staff": (cd(2), "child deaths at the start", [L[c][-1][0] for c in ids]), "cash for the poor": (g("poor", 1, "d"), "poor at the start", [L[c][-1][2] for c in ids]), "tax on tobacco": (g("adult_deaths", 3, "d"), "smokers", [L[c][-1][3] for c in ids]), "ban on tobacco": (g("adult_deaths", 3, "d"), "smokers", [L[c][-1][3] for c in ids]), "roads": (g("output", 3), "reach", [L[c][-1][1] for c in ids]), "teachers": (g("learning", 2, "d"), "reach", [L[c][-1][1] for c in ids])}[name]
        print("  rank correlation of the last gain with %s: %.2f" % (a[1], cor(a[0], a[2])))


def ranges(C, K, L):
    """Which links of grade C or D, at the ends of their range, turn the sign of what a tool does."""
    k = {n: i for i, n in enumerate(C + K)}; any_ = next(iter(L.values())); names = ["health staff", "teachers", "cash for the poor", "tax on tobacco", "ban on tobacco", "roads"]; want = ["child_deaths", "adult_deaths", "births", "homicides", "attendance", "order", "output", "debt", "living"]; found = {}
    eff = lambda run, t, w: run[1 + t][k[w]] / (1 if w in C else max(1e-9, abs(run[0][k[w]]))) - run[0][k[w]] / (1 if w in C else max(1e-9, abs(run[0][k[w]])))
    for id, r in L.items():
        for label, end, run in r[1:]:
            for t, tn in enumerate(names):
                for w in want:
                    a, b = eff(r[0][2], t, w), eff(run, t, w)
                    if max(abs(a), abs(b)) > 5e-4 and a * b < 0: found.setdefault((label, end, tn, w), []).append(id)
    print("signs that turn, with the number of countries out of %d (effects above 0.05 percent):" % len(L))
    for key, v in sorted(found.items(), key=lambda e: -len(e[1]))[:25]: print("  %-28s %-4s  %-18s on %-13s %d" % (*key, len(v)))
    size = {}
    for id, r in L.items():
        for label, end, run in r[1:]:
            for t, tn in enumerate(names):
                for w in want: size.setdefault((label, tn, w), []).append(abs(eff(run, t, w) - eff(r[0][2], t, w)) / max(1e-4, abs(eff(r[0][2], t, w))) if abs(eff(r[0][2], t, w)) > 5e-4 else 0)
    print("largest changes of a tool's effect (median of countries, 1 = by all of itself):"); [print("  %-28s %-18s on %-13s %.2f" % (*key, np.median(v))) for key, v in sorted(size.items(), key=lambda e: -np.median(e[1]))[:10]]


def shock(C, K, L):
    rows = []; years = (3, 5, 10, 20, 40, 60)
    for id, (size, a, b) in L.items(): rows.append([size * 100] + [(b[y - 1][0] / a[y - 1][0] - 1) * 100 for y in years] + [(b[9][1] - a[9][1]) * 100])
    R = np.array(rows); print("three bad deviations of growth in year 2, with machines lost; output a head against the quiet path, %"); print("size  ", q(R[:, 0], 1))
    for i, y in enumerate(years): print("year %2d" % y, q(R[:, 1 + i]))
    print("debt, points, year 10", q(R[:, -1], 1)); print("back within 1 percent after ten years: %d of %d; still more than 2 percent below after 40: %d" % ((R[:, 3] > -1).sum(), len(R), (R[:, 5] < -2).sum()))


def half(folder):
    """Two steps a month against one, beside the spread between seeds."""
    one = {int(f.split("one")[-1][:-5]): json.load(open(f)) for f in glob.glob(f"{folder}/one*.json")}; two = {int(f.split("two")[-1][:-5]): json.load(open(f)) for f in glob.glob(f"{folder}/two*.json")}
    keys = next(iter(one.values()))["keys"]; ids = list(next(iter(one.values()))["lands"]); A = {s: np.array([d["lands"][c] for c in ids], float) for s, d in one.items()}; B = {s: np.array([d["lands"][c] for c in ids], float) for s, d in two.items()}; seeds = np.array(list(A.values()))
    print("half step against full step: mean distance over countries and seeds, as part of the deviation between %d seeds (bar: 1)" % len(A)); bad = 0
    for k in ("pop", "births", "child_deaths", "adult_deaths", "output", "debt", "taken", "spent", "jobless", "gini", "order", "integrity", "knowhow", "school", "homicides", "attendance", "machines", "roads", "short"):
        i = keys.index(k); row = []
        for y in (10, 30):
            sd = seeds[:, :, y, i].std(0, ddof=1); d = np.mean([abs(B[s][:, y, i] - A[s][:, y, i]) for s in B], 0); row.append(float(d.mean() / sd.mean())); bad += row[-1] > 1
        print("  %-14s year 10 %.3f   year 30 %.3f%s" % (k, *row, "" if max(row) <= 1 else "   ABOVE THE BAR"))
    print("above the bar:", bad)


if __name__ == "__main__" and sys.argv[2] == "half": half(sys.argv[1])
elif __name__ == "__main__": globals()[sys.argv[2]](*load(sys.argv[1], sys.argv[2]))
