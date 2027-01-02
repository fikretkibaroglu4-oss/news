"""Published series as {country: {year: value}} and the few things worked out from them that both build.py and fit.py need. No network."""
import gzip, json, math, pathlib
HERE = pathlib.Path(__file__).resolve().parent; ROOT = HERE.parent.parent
RAW = json.loads(gzip.open(HERE / "raw.json.gz").read())["series"]
ROADS = 0.106                # output gained from public capital (Bom and Ligthart 2014)
ALPHA, WEAR = 0.35, 0.05     # share of capital in output (Gollin 2002: labour share of two thirds once the self-employed are counted); wear of machines and buildings a year


def at(name, c, year, reach=0):
    """Value of a year; a straight line between two published years; else the nearest one within `reach` years. None if there is nothing."""
    s = RAW[name].get(c)
    if not s: return None
    if str(year) in s: return s[str(year)]
    ys = sorted(map(int, s)); lo = [y for y in ys if y < year]; hi = [y for y in ys if y > year]
    if lo and hi and hi[0] - lo[-1] <= 10:
        a, b = lo[-1], hi[0]; return s[str(a)] + (s[str(b)] - s[str(a)]) * (year - a) / (b - a)
    near = min(ys, key=lambda y: (abs(y - year), -y))
    return s[str(near)] if abs(near - year) <= reach else None


def near(name, c, year, reach=25):
    """(value, year it is from) of the last published year up to `year`, else the first after it."""
    s = RAW[name].get(c) or {}
    ys = [int(y) for y in s if int(y) <= year and year - int(y) <= reach]
    if ys: return s[str(max(ys))], max(ys)
    ys = [int(y) for y in s if int(y) > year and int(y) - year <= 3]
    return (s[str(min(ys))], min(ys)) if ys else (None, None)


def logit(p): p = min(99.9, max(0.1, p)) / 100; return math.log(p / (1 - p))


CONDS = json.loads((ROOT / "game/core/data/links.json").read_text())["conditions"]
def to_z(name, v):
    """A condition on the scale on which causes add up; the core has the same in CoreState.to_z."""
    d = CONDS[name]; k = d["kind"]
    if k == "index": return v
    if k == "log": return math.log(max(d.get("least", 0.01), v + d.get("plus", 0)))
    top = d.get("of", 100.0); q = min(0.999, max(0.001, v / top)); return math.log(q / (1 - q))


def finished(e):
    """Years of school that somebody has in the end where pupils can expect e years in class: classes are repeated and left, far more where school is short.
    B: what the mean years of all over 25 (UNDP) say about those who joined them, 146 countries, against years expected 10 to 15 years before: 5.5 of 7.7, 9.7 of 11, 12.9 of 13.2, 15.8 of 16.8."""
    return e / (1 + (5.8 / max(1.0, e)) ** 3.3)


_k = {}
def capital(c, year):
    """Machines and buildings in constant dollars by adding up investment since the first year published (perpetual inventory)."""
    if c not in _k:
        s = {int(y): v for y, v in (RAW["invest_real"].get(c) or {}).items() if v > 0}; out = {}
        if len(s) >= 8:
            y = min(s); ys = sorted(s); early = [s[q] for q in ys[:5]]
            g = min(0.08, max(0.0, (math.log(s[ys[min(10, len(ys) - 1)]]) - math.log(s[y])) / max(1, ys[min(10, len(ys) - 1)] - y)))
            k = sum(early) / len(early) / (g + WEAR)
            for q in range(y, max(s) + 1):
                out[q] = k; k = k * (1 - WEAR) + s.get(q, s[max(p for p in s if p <= q)])
        _k[c] = out
    return _k[c].get(year)
