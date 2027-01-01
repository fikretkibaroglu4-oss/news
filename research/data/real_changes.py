#!/usr/bin/env python3
"""How much did conditions really change in ten years? World Bank, all countries, all ten-year windows from 2000. Against 'every start is a resting point'."""
import json, math, statistics as st, urllib.request, concurrent.futures as cf
K = {"child_deaths": "SH.DYN.MORT", "homicides": "VC.IHR.PSRC.P5", "power": "EG.ELC.ACCS.ZS", "poverty": "SI.POV.DDAY", "schooling": "SE.ADT.LITR.ZS", "road_deaths": "SH.STA.TRAF.P5", "dust": "EN.ATM.PM25.MC.M3", "idle_youth": "SL.UEM.NEET.ZS", "order (WGI score)": "GOV_WGI_PV.SC", "integrity (WGI score)": "GOV_WGI_CC.SC", "freedom (WGI score)": "GOV_WGI_VA.SC", "doctors": "SH.MED.PHYS.ZS", "water": "SH.H2O.BASW.ZS", "arms share": "MS.MIL.XPND.GD.ZS", "births": "SP.DYN.TFRT.IN", "over 65": "SP.POP.65UP.TO.ZS"}
ids = {c["iso3Code"] if "iso3Code" in c else c["id"] for c in json.load(urllib.request.urlopen("https://api.worldbank.org/v2/country?format=json&per_page=400"))[1] if c["region"]["value"] != "Aggregates"}
def get(k):
    for src in ("", "&source=3"):
        try:
            d = json.load(urllib.request.urlopen(f"https://api.worldbank.org/v2/country/all/indicator/{K[k]}?format=json&per_page=20000&date=1999:2025{src}", timeout=60))
            if len(d) > 1 and d[1]: return k, [(r["countryiso3code"], int(r["date"]), r["value"]) for r in d[1] if r["value"] is not None and r["countryiso3code"] in ids]
        except Exception as e: err = e
    return k, []
with cf.ThreadPoolExecutor(8) as ex:
    for k, rows in ex.map(get, K):
        x = {(c, y): v for c, y, v in rows}; ch = [(v, x[(c, y + 10)]) for (c, y), v in x.items() if (c, y + 10) in x]
        if len(ch) < 50: print(k, "too few windows", len(ch)); continue
        d = [b - a for a, b in ch]; q = sorted(map(abs, d))
        print("%-28s windows %5d  median change %+.2f  typical size %.2f  nine in ten below %.2f  same direction %.0f%%  median yearly rate %+.1f%%" % (k, len(d), st.median(d), q[len(q)//2], q[int(.9*len(q))], 100*max(sum(z < 0 for z in d), sum(z > 0 for z in d))/len(d), 100*(st.median([math.log(max(b,.01)/max(a,.01)) for a, b in ch])/10)))
