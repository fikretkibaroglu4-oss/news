#!/usr/bin/env python3
"""tools/cache -> game/data/countries.json and world.json. Run with python3 -I after fetch.py and map/build.sh.

Status of a fact:
  verified   published statistic, and where a second source also publishes it the two agree (TOL)
  estimated  modelled by the source, an IMF figure no second source confirms, sources disagree, or derived here
  missing    no value found. Shown as missing. The engine then starts from the median country, listed under "assumed".
Nothing dated after 2025 enters a fact, except leaders, whose term must cover 1 January 2026."""
import csv, json, math, pathlib, re, statistics, subprocess, sys
ROOT = pathlib.Path(__file__).resolve().parents[2]; RAW = ROOT / "tools/cache/data"; MAP = ROOT / "tools/cache/map"; OUT = ROOT / "game/data"
START, LAST = "2026-01-01", 2025
TOL = {"gdp": ("rel", .05), "population": ("rel", .03), "growth": ("abs", .75), "inflation": ("abs", 1.0), "debt": ("abs", 5.0), "balance": ("abs", 1.0)}
IMFID = {"XKX": "UVK", "PSE": "WBG"}
def raw(n): return json.loads((RAW / f"{n}.json").read_text())
def have(n): return (RAW / f"{n}.json").exists()
def series(n):
    out = {}
    for c, y, v in raw(n)["data"]["rows"]:
        if y <= LAST: out.setdefault(c, {})[y] = v
    return out
ids = [i for i in json.loads((OUT / "map.json").read_text())["countries"] if i not in ("ATA", "ESH", "VAT", "ZZZ")]
assert len(ids) == 196
WB = {k: series("wb_" + k) for k in ("gdp", "growth", "inflation", "unemployment_ilo", "debt", "balance", "milex", "population", "pop_growth", "openness", "oil_rents", "gas_rents", "energy_imports")}
WGI = {k: series("wgi_" + k) for k in ("stability", "integrity", "freedom")}
IMF = {k: {c: {int(y): v for y, v in s.items() if int(y) <= LAST} for c, s in raw("imf_" + k)["data"].items()} for k in ("gdp", "growth", "inflation", "unemployment", "debt", "balance", "population")}
def un(i, grp, item): return {y: v for it, y, v in raw("un_" + i)["data"][grp] if it == item and y <= LAST} if have("un_" + i) else {}
GDP = "Gross Domestic Product (GDP)"
def scaled(s, f): return {y: v * f for y, v in s.items()}
def last(s, oldest=2019):
    y = max((y for y in s if y >= oldest), default=None)
    return (s[y], y) if y else (None, None)
def near(k, a, b):
    kind, t = TOL[k]; return abs(a - b) <= (t * max(abs(a), abs(b)) if kind == "rel" else t)
def choose(k, options, modelled=()):
    """options: [(source, series)] in order of preference. Newest year wins, then order."""
    best = None
    for src, s in options:
        v, y = last(s)
        if v is not None and (best is None or y > best[1]): best = (v, y, src)
    if best is None: return {"v": None, "status": "missing"}
    v, y, src = best
    others = [s[y] for o, s in options if o != src and y in s]
    if src in modelled or (others and k in TOL and not any(near(k, v, o) for o in others)): st = "estimated"
    elif others: st = "verified"
    else: st = "verified" if src in ("wb", "sipri") else "estimated"
    return {"v": round(v, 4), "source": src, "date": str(y), "status": st}

# --- Names, regions, borders from Natural Earth ------------------------------
SHP = next((MAP / "ne_10m_admin_0_countries").glob("*.shp")); MS = str(ROOT / "tools/map/node_modules/.bin/mapshaper")
text = subprocess.run([MS, str(SHP), "-filter-fields", "ADM0_A3,ISO_A3_EH,NAME_EN,NAME_LONG,FORMAL_EN,SUBREGION,UN_A3", "-o", "-", "format=csv"], capture_output=True, text=True, check=True).stdout
fix = {"KOS": "XKX", "PSX": "PSE", "SDS": "SSD"}
NE = {}
for r in csv.DictReader(text.splitlines()): NE[fix.get(r["ADM0_A3"], r["ADM0_A3"])] = r
subprocess.run([MS, str(MAP / "world.json"), "-o", str(MAP / "topo.json"), "format=topojson", "force"], capture_output=True, check=True)
topo = json.loads((MAP / "topo.json").read_text()); users = {}
def arcs(x):
    if isinstance(x, int): yield x if x >= 0 else ~x
    else:
        for e in x: yield from arcs(e)
for g in next(iter(topo["objects"].values()))["geometries"]:
    for a in set(arcs(g.get("arcs", []))): users.setdefault(a, set()).add(g["properties"]["id"])
neighbors = {i: set() for i in ids}; shore = set()
for u in users.values():
    if len(u) == 1: shore |= u
    for a in u:
        if a in neighbors: neighbors[a] |= {b for b in u if b != a and b in neighbors}
landlocked = {r["iso"] for r in raw("wd_landlocked")["data"]} | {i for i in ids if i not in shore}

# --- People ------------------------------------------------------------------
def day(r, k): return r.get(k, "")[:10]
def people(name):
    """Who held the post on 1 January 2026."""
    by = {}
    for r in raw(name)["data"]:
        if r["rank"].endswith("DeprecatedRank") or day(r, "start") > START or (day(r, "end") and day(r, "end") <= START): continue
        by.setdefault(r["iso"], []).append(r)
    out = {}
    for i, rows in by.items():
        pref = [r for r in rows if r["rank"].endswith("PreferredRank")] or rows
        newest = max(day(r, "start") for r in pref)
        group = [r for r in pref if day(r, "start") == newest] if name.endswith("government") or len({day(r, "start") for r in pref}) == 1 or i != "AND" else pref
        if i == "SMR" and newest < "2025-10-01": continue   # captains regent serve six months, so this entry is out of date
        names = sorted({r["vLabel"] for r in group if not re.fullmatch(r"Q\d+", r["vLabel"])})
        if names: out[i] = {"v": " and ".join([", ".join(names[:-1]), names[-1]] if len(names) > 1 else names), "source": "wikidata", "date": ("since " + newest) if newest else "start not recorded", "status": "verified" if newest else "estimated"}
    return out
missing = {"v": None, "status": "missing"}
hos = people("wd_head_of_state"); hog = people("wd_head_of_government")
capitals = {}
for r in raw("wd_capital")["data"]:
    if r["rank"].endswith("DeprecatedRank") or day(r, "start") > START or (day(r, "end") and day(r, "end") <= START): continue
    capitals.setdefault(r["iso"], []).append((r["rank"].endswith("PreferredRank"), r["vLabel"]))

# --- Organisations, wars, elections ------------------------------------------
# name in Wikidata -> (name in the game, bond, mutual defence). Bond and defence are game design, membership is data.
BLOCS = {"NATO": ("NATO", 30, True), "European Union": ("European Union", 30, False), "Collective Security Treaty Organization": ("CSTO", 28, True), "African Union": ("African Union", 8, False),
  "Association of Southeast Asian Nations": ("ASEAN", 18, False), "ASEAN": ("ASEAN", 18, False), "Arab League": ("Arab League", 14, False), "Gulf Cooperation Council": ("GCC", 22, True),
  "Cooperation Council for the Arab States of the Gulf": ("GCC", 22, True), "Shanghai Cooperation Organisation": ("SCO", 12, False), "BRICS": ("BRICS", 12, False), "Caribbean Community": ("CARICOM", 20, False),
  "Mercosur": ("Mercosur", 16, False), "Economic Community of West African States": ("ECOWAS", 14, False), "OPEC": ("OPEC", 8, False), "Commonwealth of Nations": ("Commonwealth", 6, False),
  "Group of Seven": ("G7", 16, False), "G7": ("G7", 16, False), "Eurasian Economic Union": ("EAEU", 16, False), "Organisation of Islamic Cooperation": ("OIC", 6, False), "Pacific Islands Forum": ("Pacific Islands Forum", 14, False),
  "Alliance of Sahel States": ("Alliance of Sahel States", 30, True), "Organization of American States": ("OAS", 6, False)}
member = {i: set() for i in ids}; un_members = set()
for r in raw("wd_members")["data"]:
    if day(r, "start") > START or (day(r, "end") and day(r, "end") <= START) or re.search("observer|partner|suspend|candidate|associate", r.get("role", ""), re.I): continue
    i = r["iso"]
    if r["orgLabel"] == "United Nations": un_members.add(i)
    elif r["orgLabel"] in BLOCS and i in member: member[i].add(BLOCS[r["orgLabel"]][0])

def elections():
    out = {}
    by = {}
    for r in raw("wd_elections")["data"]: by.setdefault(r["iso"], set()).add(r["date"][:7])
    for i, ds in by.items():
        months = sorted({int(d[:4]) * 12 + int(d[5:7]) - 1 for d in ds}); gaps = [b - a for a, b in zip(months, months[1:]) if b - a >= 20]
        term = min(7, max(2, round(statistics.median(gaps) / 12))) if gaps else 5
        at = months[-1]
        while at < 2026 * 12: at += term * 12
        out[i] = {"year": at // 12, "month": at % 12 + 1, "term": term}
    return out
polls = elections() if have("wd_elections") else {}
nuclear = {r["iso"] for r in raw("wd_nuclear")["data"]}

# --- Countries ---------------------------------------------------------------
def r(x, n=2): return None if x is None else round(x, n)
rows = {}
for i in ids:
    m = IMFID.get(i, i); I = {k: IMF[k].get(m, {}) for k in IMF}; W = {k: WB[k].get(i, {}) for k in WB}
    real = un(i, "constant", GDP)
    un_growth = {y: (v / real[y - 1] - 1) * 100 for y, v in real.items() if real.get(y - 1)}
    f = {"gdp": choose("gdp", [("wb", scaled(W["gdp"], 1e-9)), ("imf", I["gdp"]), ("un", scaled(un(i, "current", GDP), 1e-9))]),
         "population": choose("population", [("wb", scaled(W["population"], 1e-6)), ("imf", I["population"])]),
         "growth": choose("growth", [("wb", W["growth"]), ("imf", I["growth"]), ("un", un_growth)]),
         "inflation": choose("inflation", [("wb", W["inflation"]), ("imf", I["inflation"])]),
         "unemployment": choose("unemployment", [("imf", I["unemployment"]), ("ilo", W["unemployment_ilo"])], ("ilo",)),
         "debt": choose("debt", [("imf", I["debt"]), ("wb", W["debt"])]),
         "balance": choose("balance", [("imf", I["balance"]), ("wb", W["balance"])]),
         "milex": choose("milex", [("sipri", W["milex"])]),
         "head_of_state": hos.get(i, missing), "head_of_government": hog.get(i, missing)}
    caps = capitals.get(i, []); caps = [c for c in caps if c[0]] or caps
    names = sorted({c[1] for c in caps})
    f["capital"] = {"v": " and ".join(names[:3]), "source": "wikidata", "date": START, "status": "verified"} if names else missing
    for k in WGI:
        v, y = last(WGI[k].get(i, {}))
        f[k] = {"v": r((v + 2.5) * 20, 1), "source": "wgi", "date": str(y), "status": "estimated"} if v is not None else missing
    growths = [v for y, v in (W["growth"] or I["growth"]).items() if y >= 2016]
    x, mm, gdp_un = un(i, "current", "Exports of goods and services"), un(i, "current", "Imports of goods and services"), un(i, "current", GDP)
    open_, oy = last(W["openness"]); osrc = "wb"
    if open_ is None: open_, oy = last({y: (x[y] + mm[y]) / gdp_un[y] * 100 for y in x if y in mm and gdp_un.get(y)}); osrc = "un"
    rents = (last(W["oil_rents"], 2016)[0] or 0) + (last(W["gas_rents"], 2016)[0] or 0); imp = last(W["energy_imports"], 2015)[0]
    if imp is None: energy = rents * .7 if rents > 1 else -2.0
    elif imp < 0: energy = rents * -imp / (100 - imp)
    else: energy = -4.0 * imp / 100
    pg = last(W["pop_growth"])[0]
    if pg is None: p = I["population"]; pg = (p[2025] / p[2024] - 1) * 100 if 2024 in p and 2025 in p else None
    n = NE[i]
    rows[i] = {"name": n["NAME_EN"], "official": n["FORMAL_EN"] or n["NAME_LONG"], "capital": f["capital"]["v"] or "", "region": n["SUBREGION"], "blocs": sorted(member[i]), "neighbors": sorted(neighbors[i]), "coastal": i not in landlocked,
               "openness": r(open_, 1), "energy_exports": r(energy, 1), "pop_growth": r(pg), "nuclear": i in nuclear, "election": polls.get(i, {}), "facts": f, "trend": r(statistics.median(growths)) if growths else None}
def median(get): return statistics.median(v for v in map(get, rows.values()) if v is not None)
KEYS = {"gdp": "gdp", "pop": "population", "growth": "growth", "inflation": "inflation", "unemployment": "unemployment", "debt": "debt", "balance": "balance", "milex": "milex", "stability": "stability", "integrity": "integrity", "freedom": "freedom"}
med = {k: median(lambda c, k=k: c["facts"][k]["v"]) for k in KEYS.values()}; med_open, med_pg, med_trend = (median(lambda c, k=k: c[k]) for k in ("openness", "pop_growth", "trend"))
for c in rows.values():
    assumed = [k for k, v in KEYS.items() if c["facts"][v]["v"] is None]
    s = {k: c["facts"][v]["v"] if c["facts"][v]["v"] is not None else r(med[v]) for k, v in KEYS.items()}
    for k, m in (("openness", med_open), ("pop_growth", med_pg)):
        if c[k] is None: c[k] = r(m); assumed.append(k)
    t = c.pop("trend"); s["trend"] = r(min(7.0, max(-1.0, t if t is not None else med_trend)))
    # No comparable approval poll exists for 196 countries. Derived: order and growth help, prices and joblessness hurt.
    s["approval"] = r(min(64.0, max(30.0, 46 + .12 * (s["stability"] - 50) + 1.1 * max(-4, min(5, s["growth"] - 2)) - .35 * min(30, max(0, s["inflation"] - 3)) - .3 * max(0, s["unemployment"] - 7))), 1)
    c["start"] = s; c["assumed"] = assumed
    for k in ("stability", "integrity", "freedom"): c["facts"].pop(k)

def when(n): return raw(n)["retrieved"][:10]
sources = {
 "wb": {"title": "World Bank, World Development Indicators, updated " + raw("wb_gdp")["data"]["updated"], "short": "World Bank", "url": "https://data.worldbank.org", "retrieved": when("wb_gdp")},
 "sipri": {"title": "Stockholm International Peace Research Institute, through World Development Indicators", "short": "SIPRI via World Bank", "url": "https://data.worldbank.org/indicator/MS.MIL.XPND.GD.ZS", "retrieved": when("wb_milex")},
 "ilo": {"title": "International Labour Organization modelled estimates, through World Development Indicators", "short": "ILO via World Bank", "url": "https://data.worldbank.org/indicator/SL.UEM.TOTL.ZS", "retrieved": when("wb_unemployment_ilo")},
 "imf": {"title": "International Monetary Fund, World Economic Outlook, October 2026", "short": "IMF", "url": "https://www.imf.org/external/datamapper", "retrieved": when("imf_gdp")},
 "un": {"title": "United Nations Statistics Division, National Accounts Main Aggregates", "short": "United Nations", "url": "https://data.un.org/legacy/Data.aspx?d=SNAAMA", "retrieved": when("un_PRK")},
 "wgi": {"title": "World Bank, Worldwide Governance Indicators", "short": "World Bank WGI", "url": "https://www.worldbank.org/en/publication/worldwide-governance-indicators", "retrieved": when("wgi_stability")},
 "wikidata": {"title": "Wikidata, statements valid on 1 January 2026", "short": "Wikidata", "url": "https://www.wikidata.org", "retrieved": when("wd_head_of_state")}}
(OUT / "countries.json").write_text(json.dumps({"start": START, "retrieved": when("wb_gdp"), "sources": sources, "countries": rows}, ensure_ascii=False, separators=(",", ":")))
json.dump({"un": sorted(un_members & set(ids)), "landlocked": sorted(landlocked & set(ids))}, open(RAW.parent / "check.json", "w"))
import collections
for k in ("gdp", "population", "growth", "inflation", "unemployment", "debt", "balance", "milex", "head_of_state", "head_of_government", "capital"):
    print(k, dict(collections.Counter(c["facts"][k]["status"] for c in rows.values())), "missing:", [i for i in ids if rows[i]["facts"][k]["status"] == "missing"][:12])
