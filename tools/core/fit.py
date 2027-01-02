#!/usr/bin/env python3
"""Sizes of links, catching up, world trends and luck, from changes inside countries, together with what studies say beforehand.
Change of a condition = world trend + catching up x distance to what is usual + links x change of causes + the rest. Spans of ten years; of three for
conditions that answer within 18 months, since an upswing or a slump is over after ten.
How studies and history are weighed: a regression on history is biased to an unknown degree (rich years bring many things at once, badly measured causes look
weak, help goes where need is). That unknown is given the same width as the studies' own range. So history can move a link halfway at most, and a weak
regression moves it hardly at all. Trend and catching up are then estimated with the links held at their new size. Judged on countries left out.
Writes "fit" into links.json and everything else into fitted.json."""
import json, math, sys
import numpy as np
from panel import RAW, HERE, ALPHA, ROADS, at, capital, logit, near, to_z
ln = lambda v: None if v is None or v <= 0 else math.log(v)
lg = lambda v: None if v is None else logit(v)
def mul(*v): return None if any(x is None for x in v) else math.prod(v)
def income(c, y): return ln(None if not at("gdp_ppp_real", c, y) or not at("pop", c, y) else at("gdp_ppp_real", c, y) / at("pop", c, y))
def perhead(name):   # a share of GDP as money per head, constant prices
    def f(c, y): i = income(c, y); s = at(name, c, y); return None if i is None or not s else i + math.log(s / 100)
    return f
def adult(c, y): a, b = at("adult_m", c, y), at("adult_f", c, y); return None if not a or not b else math.log((a + b) / 2)
def knowhow(c, y):
    k = capital(c, y); q = at("gdp_real", c, y); e = at("employed", c, y); p = at("pop", c, y); s = at("attained", c, y, 10)
    return None if not k or not q or not e or not p else math.log(q) - ALPHA * math.log(k) - ROADS * math.log(k / p) - (1 - ALPHA) * (math.log(e * p) + 0.09 * (near("test_scores", c, 2025)[0] or 412) / 470 * (s or 0))      # roads move with the whole stock: their own series does not exist
def growth(c, y):    # above zero in an upswing: how this decade's growth compares with the one before: what people are used to
    a, b, d = income(c, y), income(c, y - 3), income(c, y - 10); return None if None in (a, b, d) else (a - b) / 3 - (b - d) / 7
def of(name, series): return lambda c, y: None if (v := at(series, c, y)) is None else to_z(name, v)
SERIES = {**{k: of(k, v) for k, v in {"child_deaths": "child_deaths", "births": "births", "water": "water", "power": "power", "homicides": "homicides", "road_deaths": "road_deaths", "integrity": "wgi_integrity", "order": "wgi_order", "attendance": "school_life", "invest": "invest"}.items()},
 "adult_deaths": adult, "knowhow": knowhow,
 "income": income, "living": income, "family_living": income, "health": perhead("health_all"), "schools": perhead("schools_gov"), "schooling": lambda c, y: at("attained", c, y), "jobless_young": lambda c, y: lg(at("youth_unemployment", c, y)),
 "inequality": lambda c, y: lg(at("gini", c, y)), "upswing": growth}
LONG = [(2000, 2010), (2010, 2019)]; SHORT = [(y, y + 3) for y in range(2001, 2019, 3)]
LINKS = HERE.parent.parent / "game/core/data/links.json"; SPEC = json.loads(LINKS.read_text())
rng = np.random.default_rng(7)


def rows(target, drivers, spans=LONG):
    out = []; d0 = SPEC["conditions"].get(target, {}); t_stops = to_z(target, d0["stops"]) if "stops" in d0 else None
    for a, b in spans:
        usual = []
        for c in RAW["pop"]:
            y, x = SERIES[target](c, a), income(c, a)
            if y is not None and x is not None: usual.append((c, x, y))
        if len(usual) < 40: continue
        slope, base = np.polyfit([u[1] for u in usual], [u[2] for u in usual], 1); mean = np.mean([u[1] for u in usual])
        for c, x, y in usual:
            z = SERIES[target](c, b); d = [None if None in (p := SERIES[k](c, b), q := SERIES[k](c, a)) else p - q for k in drivers]
            if z is None or c not in RAW["births"]: continue
            T = b - a
            still = 1.0 if t_stops is None else max(0.0, 1 - math.exp(t_stops - y))      # part of the world trend that is left at this level
            out.append((c, (z - y) / T, (base + slope * x - y) / T, slope * (mean - x) / T, [0.0 if v is None else v / T for v in d], sum(v is None for v in d), T, a, still))
    return out


def solve(R, prior, width, keep=None):
    """Posterior of [trend, catching up, catching up of the poor, links]. Missing causes count as no change and widen nothing: they are few."""
    X = np.array([[r[8], r[2], r[3], *r[4]] for r in R]); y = np.array([r[1] for r in R]); free = np.array([1.0, 0.3, 0.3] + width); mid = np.array([0.0, 0.0, 0.0] + prior)
    s2 = np.var(y)
    for _ in range(20):
        A = X.T @ X / s2 + np.diag(1 / free ** 2); b = np.linalg.solve(A, X.T @ y / s2 + mid / free ** 2); s2 = np.mean((y - X @ b) ** 2)
    return b, np.sqrt(np.diag(np.linalg.inv(A))), s2


def weigh(t, L, R, fast):
    """Link sizes after history: [before, regression, its error, after, width after]."""
    if not L: return []
    use = rows(t, [l["from"] for l in L], SHORT) if fast else R
    b, se, _ = solve(use, [0.0] * len(L), [20.0] * len(L)); out = []
    for l, v, e in zip(L, b[3:], se[3:]):
        w = (l["high"] - l["low"]) / 4; a, h = 1 / w ** 2, 1 / (e ** 2 + w ** 2); new = (a * l["w"] + h * v) / (a + h)
        out.append([l["w"], float(v), float(e), float(min(l["high"], max(l["low"], new))), float((a + h) ** -0.5)])
    return out


STAY = 10.0      # years within which what moves a country for reasons nobody has named dies down
def unexplained(t, span):
    """{country: speed that trend, catching up and links leave unexplained}, with the sizes in links.json."""
    d = SPEC["conditions"][t]; L = [l for l in SPEC["links"] if l["to"] == t and l["from"] in SERIES]; T = span[1] - span[0]; part = lambda k: (1 - math.exp(-k * T))
    return {r[0]: r[1] - d["trend"] * r[8] - part(d["own"]) * r[2] - part(d["poor"]) * r[3] - sum(l["fit"] * v for l, v in zip(L, r[4])) for r in rows(t, [l["from"] for l in L], [span])}
def keeps(t):
    """How much of it is still there in the ten years after. Only where it is there beyond doubt."""
    a, b = unexplained(t, LONG[0]), unexplained(t, LONG[1]); c = [k for k in a if k in b]
    if len(c) < 60: return 0.0, 0.0
    x, y = np.array([a[k] for k in c]), np.array([b[k] for k in c]); ok = (abs(x - np.median(x)) < np.percentile(abs(x - np.median(x)), 97)) & (abs(y - np.median(y)) < np.percentile(abs(y - np.median(y)), 97)); x, y = x[ok] - x[ok].mean(), y[ok] - y[ok].mean()
    s = (x @ y) / (x @ x); e = math.sqrt(np.mean((y - s * x) ** 2) / (x @ x)); return (round(float(min(1, s)), 3) if s > 2 * e else 0.0), round(float(1 - np.mean((y - s * x) ** 2) / np.mean(y ** 2)), 3)


def main():
    path, spec, out = LINKS, SPEC, {}
    print("%-13s %4s | %s | %s" % ("condition", "n", "held out R2: +catching up, +links", "trend a year; catching up own, poor; luck a year; links: study, regression (error) -> used"))
    for t, info in spec["conditions"].items():
        if t not in SERIES: continue
        L = [l for l in spec["links"] if l["to"] == t and l["from"] in SERIES]; D = [l["from"] for l in L]; R = rows(t, D); fast = info["pace"] <= 1.5
        names = sorted({r[0] for r in R}); rng.shuffle(names); err = np.zeros(3); y = np.array([r[1] for r in R])
        off = lambda r, W: (r[0], r[1] - sum(w[3] * d for w, d in zip(W, r[4])), r[2], r[3], [], 0, r[6], r[7], r[8])
        for f in range(10):
            test = set(names[f::10]); tr = [r for r in R if r[0] not in test]; te = [r for r in R if r[0] in test]; W = weigh(t, L, tr, fast)
            err[0] += sum((r[1] - np.mean([q[1] for q in tr])) ** 2 for r in te)
            for m, V in ((1, []), (2, W)):
                b, _, _ = solve([off(r, V) for r in tr], [], []); err[m] += sum((off(r, V)[1] - np.dot([r[8], r[2], r[3]], b)) ** 2 for r in te)
        r2 = 1 - err[1:] / err[0]; W = weigh(t, L, R, fast); b, se, s2 = solve([off(r, W) for r in R], [], [])
        T = float(np.mean([r[6] for r in R])); noise = 0.0
        if t in ("integrity", "order"): noise = 2 * float(np.mean([v for c in RAW["wgi_%s_se" % t].values() for v in c.values()])) ** 2 * 0.5   # half: errors of one source are much alike from year to year
        walk = math.sqrt(max(1e-8, s2 * T - noise / T)); kappa = lambda k: -math.log(1 - min(0.95, max(0.0, k))) / T
        out[t] = {"trend": round(float(b[0]), 5), "own": round(kappa(b[1]), 5), "poor": round(kappa(b[2]), 5), "walk": round(walk, 5), "n": len(R), "held_out": [round(float(v), 3) for v in r2], "links": {k: [round(v, 4) for v in w] for k, w in zip(D, W)}}
        for l, w in zip(L, W): l["fit"] = round(w[3], 4)
        info.update({k: out[t][k] for k in (("walk",) if info.get("by") else ("trend", "own", "poor", "walk"))})      # know-how moves by CoreKnow
        o = out[t]; print("%-13s %4d | %5.2f %5.2f | %+.4f; %.3f %.3f; %.3f; %s" % (t, len(R), *r2, o["trend"], o["own"], o["poor"], o["walk"], ", ".join("%s %.2f, %.2f (%.2f) -> %.2f" % (k, *w[:4]) for k, w in o["links"].items())))
    for t, info in spec["conditions"].items():
        if t in SERIES and not info.get("by"): info["keep"], gain = keeps(t); out[t]["keep"] = [info["keep"], gain]; print("  %-13s of what was unexplained in 2000-2010 stays %.2f, which explains %.2f of what is unexplained after" % (t, info["keep"], gain))
    (HERE / "fitted.json").write_text(json.dumps(out, indent=1) + "\n")
    lines = lambda v: ",\n".join(" " + json.dumps(x) for x in v)
    path.write_text('{\n"note": %s,\n"conditions": {\n%s\n},\n"links": [\n%s\n]\n}\n' % (json.dumps(spec["note"]), ",\n".join(' %s: %s' % (json.dumps(k), json.dumps(v)) for k, v in spec["conditions"].items()), lines(spec["links"])))


def without(fold, folds, path):
    """The same sizes estimated without every country of one fold, for judging the replay on exactly those. Writes them to `path` and changes nothing else."""
    global rows
    every = rows; out_ = set(sorted(RAW["pop"])[fold::folds]); rows = lambda *a, **k: [r for r in every(*a, **k) if r[0] not in out_]
    new = {"left_out": sorted(out_), "conditions": {}, "links": [l.get("fit", l["w"]) for l in SPEC["links"]]}
    for t, info in SPEC["conditions"].items():
        if t not in SERIES: continue
        L = [l for l in SPEC["links"] if l["to"] == t and l["from"] in SERIES]; R = rows(t, [l["from"] for l in L]); W = weigh(t, L, R, info["pace"] <= 1.5); T = float(np.mean([r[6] for r in R]))
        b, _, _ = solve([(r[0], r[1] - sum(w[3] * d for w, d in zip(W, r[4])), r[2], r[3], [], 0, r[6], r[7], r[8]) for r in R], [], []); kappa = lambda k: -math.log(1 - min(0.95, max(0.0, k))) / T
        new["conditions"][t] = {"trend": 0.0, "own": 0.0, "poor": 0.0} if info.get("by") else {"trend": float(b[0]), "own": kappa(b[1]), "poor": kappa(b[2])}
        for l, w in zip(L, W): new["links"][SPEC["links"].index(l)] = w[3]
    json.dump(new, open(path, "w"))


if __name__ == "__main__": main() if len(sys.argv) < 2 else without(int(sys.argv[1]), int(sys.argv[2]), sys.argv[3])
