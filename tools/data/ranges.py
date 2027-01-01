#!/usr/bin/env python3
"""What growth, prices, jobs, budgets and debt really did from 2000 to 2024, in all countries: the yardstick for ten untouched years of the
game (tests/suites/economy.gd). World Bank WDI and IMF World Economic Outlook. Writes game/tests/ranges.json."""
import datetime, json, pathlib, statistics as st
from fetch import get   # the same client, pauses and retries as the rest of the data
ROOT = pathlib.Path(__file__).resolve().parents[2]
IDS = set(json.loads((ROOT / "game/data/countries.json").read_text())["countries"])
out, src = {}, {}
def put(name, rows, url):   # rows: {country: {year: value}}
    years = sorted(v for c in rows.values() for v in c.values()); q = lambda a, p: round(a[min(len(a) - 1, int(p * len(a)))], 2)
    means, spread = [], []
    for c in rows.values():
        for y in (2000, 2005, 2010, 2015):
            w = [c[t] for t in range(y, y + 10) if t in c]
            if len(w) >= 9: means.append(st.mean(w)); spread.append(st.pstdev(w))
    means.sort(); spread.sort()
    out[name] = {"year": [q(years, .005), q(years, .05), q(years, .5), q(years, .95), q(years, .995)], "decade": [q(means, .005), q(means, .05), q(means, .5), q(means, .95), q(means, .995)], "spread": [q(spread, .05), q(spread, .5), q(spread, .95)], "n": len(years)}; src[name] = url
for name, code in {"growth": "NY.GDP.MKTP.KD.ZG", "inflation": "FP.CPI.TOTL.ZG", "unemployment": "SL.UEM.TOTL.ZS"}.items():
    u = f"https://api.worldbank.org/v2/country/all/indicator/{code}?format=json&per_page=20000&date=2000:2024"; r = {}
    for x in get(u)[1]:
        if x["countryiso3code"] in IDS and x["value"] is not None: r.setdefault(x["countryiso3code"], {})[int(x["date"])] = x["value"]
    put(name, r, u)
for name, code in {"balance": "GGXCNL_NGDP", "debt": "GGXWDG_NGDP"}.items():
    u = f"https://www.imf.org/external/datamapper/api/v1/{code}"
    put(name, {c: {int(y): v for y, v in s.items() if 2000 <= int(y) <= 2024} for c, s in get(u)["values"][code].items() if c in IDS}, u)
(ROOT / "game/tests/ranges.json").write_text(json.dumps({"note": "Real yearly values 2000 to 2024. year and decade: the 0.5, 5, 50, 95 and 99.5 percent marks of single years and of ten-year means; spread: the 5, 50 and 95 percent marks of how far years within a decade scatter.", "retrieved": datetime.date.today().isoformat(), "sources": src, "ranges": out}, indent=1))
print(json.dumps(out, indent=None))
