#!/usr/bin/env python3
"""Writes start2000.json: what each country looked like around 2000 and around 2018, and its real income path. World Bank. For probe.gd replay."""
import json, urllib.request, concurrent.futures as F
I = {"child_deaths": "SH.DYN.MORT", "doctors": "SH.MED.PHYS.ZS", "homicides": "VC.IHR.PSRC.P5", "poverty": "SI.POV.DDAY", "power": "EG.ELC.ACCS.ZS", "water": "SH.H2O.BASW.ZS", "schooling": "SE.ADT.LITR.ZS", "road_deaths": "SH.STA.TRAF.P5", "idle_youth": "SL.UEM.NEET.ZS", "dust": "EN.ATM.PM25.MC.M3",
     "integrity": "GOV_WGI_CC.SC", "freedom": "GOV_WGI_VA.SC", "order": "GOV_WGI_PV.SC", "income": "NY.GDP.PCAP.KD", "births": "SP.DYN.TFRT.IN", "old": "SP.POP.65UP.TO.ZS", "pop": "SP.POP.TOTL", "gdp": "NY.GDP.MKTP.CD", "s_health": "SH.XPD.GHED.GD.ZS"}
def get(k):
    for _ in range(4):
        try:
            r = json.load(urllib.request.urlopen(f"https://api.worldbank.org/v2/country/all/indicator/{I[k]}?format=json&per_page=20000&date=1998:2019", timeout=90)); break
        except Exception: r = [0, []]
    d = {}
    for x in r[1] or []:
        if x["value"] is not None: d.setdefault(x["countryiso3code"], {})[int(x["date"])] = x["value"]
    return k, d
with F.ThreadPoolExecutor(4) as p: D = dict(p.map(get, I))
near = lambda s, ys: next((round(s[y], 4) for y in ys if y in s), None)
out = {c: {"a": {k: near(D[k].get(c, {}), [2000, 2001, 1999, 2002, 1998, 2003, 2004, 2005]) for k in I}, "b": {k: near(D[k].get(c, {}), [2018, 2019, 2017, 2016, 2015]) for k in I}, "income": [D["income"].get(c, {}).get(y) for y in range(2000, 2020)]}
       for c in json.load(open("../../game/data/countries.json"))["countries"]}
json.dump(out, open("start2000.json", "w"), separators=(",", ":"))
print({k: sum(v["a"][k] is not None and v["b"][k] is not None for v in out.values()) for k in I}, "income paths", sum(None not in v["income"] for v in out.values()))
