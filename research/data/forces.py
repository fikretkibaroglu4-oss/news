#!/usr/bin/env python3
"""forces.py: what armies own today, from what was spent since 1990 (World Bank, from SIPRI), at prices inside each country. A fifth of spending buys equipment (D; NATO asks its members for 20%), which loses 5% a year (D).
Question: does a stock behave better than today's (economy x share)^0.75, which halves an army in the month its budget is halved?"""
import json, urllib.request
def get(k):
    for _ in range(4):
        try: return json.load(urllib.request.urlopen(f"https://api.worldbank.org/v2/country/all/indicator/{k}?format=json&per_page=20000&date=1990:2025", timeout=90))[1]
        except Exception as e: err = e
    raise err
W = json.load(open("../../game/data/countries.json"))["countries"]; m = {}; g = {}; p = {}
for k, d in (("MS.MIL.XPND.CD", m), ("NY.GDP.MKTP.CD", g), ("NY.GDP.MKTP.PP.CD", p)):
    for x in get(k):
        if x["value"]: d.setdefault(x["countryiso3code"], {})[int(x["date"])] = x["value"]
out = {}
for c in W:
    if c not in m: continue
    ys = sorted(m[c]); last = ys[-1]; price = {y: max(.25, min(1.3, g[c][y] / p[c][y])) for y in g.get(c, {}) if y in p.get(c, {})}; pl = lambda y: price.get(y) or (sum(price.values()) / len(price) if price else 1)
    s = 0
    for y in range(1990, last + 1): s = s * .95 + .2 * m[c].get(y, m[c][min(ys, key=lambda z: abs(z - y))]) / 1e9 / (pl(y) ** .5)   # half at home prices, half bought abroad
    now = (W[c]["start"]["gdp"] * W[c]["start"]["milex"] / 100) ** .75; out[c] = (s, now, len(ys), .2 * m[c][last] / 1e9 / pl(last) ** .5)
top = sorted(out, key=lambda c: -out[c][0]); rk = sorted(out, key=lambda c: -out[c][1])
print(len(out), "countries, at least 20 years of figures in", sum(v[2] >= 20 for v in out.values()))
print("by stock:", " ".join("%s %.0f" % (c, out[c][0]) for c in top[:20])); print("by today's formula:", " ".join("%s %.0f" % (c, out[c][1]) for c in rk[:20]))
move = sorted(out, key=lambda c: rk.index(c) - top.index(c)); print("places gained most:", [(c, rk.index(c) - top.index(c)) for c in move[::-1][:8]], "lost most:", [(c, rk.index(c) - top.index(c)) for c in move[:8]])
c = "POL"; s, _, _, buy = out[c]; a = s
for y in range(3): a = a * .95 + buy / 2
print("Poland halves its budget: after one month stock %.1f%%, after three years %.0f%%; today's formula: %.0f%% at once" % (100 * (1 - (.05 * s - buy / 2) / 12 / s), 100 * a / s, 100 * .5 ** .75))
