#!/usr/bin/env python3
"""Writes game/data/circumstances.json: what life is like in each country at the start of the game, where no other figure of the game says it.
The advisor, the ministers and the plans use it to tell whether a decision answers a problem the country has. Starting facts, like the rest of
countries.json: each with its year, from the United Nations (Global SDG Database) and the World Bank (WDI). Missing stays missing."""
import csv, io, json, pathlib, sys, time, urllib.request
ROOT = pathlib.Path(__file__).resolve().parents[2]
def get(u, accept="application/json"):
    for n in range(4):
        try:
            with urllib.request.urlopen(urllib.request.Request(u, headers={"Accept": accept}), timeout=90) as r: return r.read().decode("utf-8", "replace")
        except Exception as e: print("  again:", u[-60:], e, file=sys.stderr); time.sleep(3)
    raise SystemExit("no answer: " + u)
UN = "https://data.un.org/legacy/ws/rest/data/IAEG-SDGs,DF_SDG_GLH/A.G.%s............?lastNObservations=1&startPeriod=2010"
BANK = "https://api.worldbank.org/v2/country/all/indicator/%s?format=json&per_page=400&mrnev=1"
# key: [what it is, unit, source, code, group of a table]
LIST = {
 "homicides": ["Homicides per 100,000 people", "", "un", "VC_IHR_PSRC", {}],
 "battle_deaths": ["Deaths in fighting in the latest year", "", "bank", "VC.BTL.DETH"],
 "unsentenced": ["Prisoners held without a sentence", "%", "un", "VC_PRS_UNSNT", {}],
 "extreme_poverty": ["People living on less than $3 a day", "%", "bank", "SI.POV.DDAY"],
 "gini": ["Income inequality (Gini index)", "", "bank", "SI.POV.GINI"],
 "doctors": ["Doctors per 10,000 people", "", "un", "SH_MED_DEN", {"OCCUPATION": "ISCO08_221"}],
 "child_deaths": ["Children who die before the age of five, per 1,000", "", "un", "SH_DYN_MORT", {"AGE": "Y0T4"}],
 "literacy": ["Adults who can read and write", "%", "bank", "SE.ADT.LITR.ZS"],
 "youth_idle": ["Young people neither in work nor in education", "%", "un", "SL_TLF_NEET", {"AGE": "Y15T24"}],
 "electricity": ["People with electricity", "%", "un", "EG_ACS_ELEC", {}],
 "water": ["People with basic drinking water", "%", "un", "SP_ACS_BSRVH2O", {}],
 "internet": ["People who use the internet", "%", "bank", "IT.NET.USER.ZS"],
 "dust": ["Fine dust in the air, micrograms per cubic metre", "", "un", "EN_ATM_PM25", {}],
 "emissions": ["Carbon dioxide per person, tonnes", "", "bank", "EN.GHG.CO2.PC.CE.AR5"],
 "old": ["People aged 65 and over", "%", "bank", "SP.POP.65UP.TO.ZS"],
 "births": ["Births per woman", "", "bank", "SP.DYN.TFRT.IN"],
 "migrants": ["Residents born abroad", "%", "bank", "SM.POP.TOTL.ZS"],
 "smoking": ["Adults who use tobacco", "%", "un", "SH_PRV_SMOK", {"AGE": "Y_GE15"}],
 "road_deaths": ["Road deaths per 100,000 people", "", "un", "SH_STA_TRAF", {}],
 "farming": ["People who work on farms, of all in work", "%", "bank", "SL.AGR.EMPL.ZS"],
 "cities": ["People who live in cities", "%", "bank", "SP.URB.TOTL.IN.ZS"],
 "women_mps": ["Women in the lower or only chamber", "%", "un", "SG_GEN_PARL", {"SEX": "F"}],
 "bribery": ["People asked for a bribe or who paid one", "%", "un", "IU_COR_BRIB", {}],
 "household_credit": ["Bank lending to households and firms, of GDP", "%", "bank", "FS.AST.PRVT.GD.ZS"],
 "slums": ["People in cities who live in slums or poor housing", "%", "un", "EN_LND_SLUM", {"URBANISATION": "U"}],
 "disaster_deaths": ["Deaths and missing people in disasters per 100,000", "", "un", "VC_DSR_MTMP", {}],
 "nuclear_share": ["Electricity from nuclear power", "%", "bank", "EG.ELC.NUCL.ZS"],
 "tourism": ["Visitors' spending, of all exports", "%", "bank", "ST.INT.RCPT.XP.ZS"],
}
GROUPS = "SEX AGE URBANISATION INCOME_WEALTH_QUANTILE EDUCATION_LEV OCCUPATION CUST_BREAKDOWN COMPOSITE_BREAKDOWN DISABILITY_STATUS ACTIVITY PRODUCT".split()
codes = json.loads((ROOT / "game/data/codes.json").read_text()); by_number = {c[1]: i for i, c in codes.items() if c[1]}
out = {i: {} for i in sorted(codes)}
for key, (title, unit, source, code, *pick) in LIST.items():
    n = 0
    if source == "bank":
        for r in json.loads(get(BANK % code))[1]:
            if r["countryiso3code"] in out and r["value"] is not None and int(r["date"]) >= 2010: out[r["countryiso3code"]][key] = [round(r["value"], 2), int(r["date"])]; n += 1
    else:
        for r in csv.DictReader(io.StringIO(get(UN % code, "text/csv"))):
            i = by_number.get(r["REF_AREA"].lstrip("0"))
            if not i or any(r[g] != pick[0].get(g, "_T") for g in GROUPS): continue
            try: v = float(r["OBS_VALUE"])
            except ValueError: continue
            y = int(r["TIME_PERIOD"][:4])
            if v == v and y >= out[i].get(key, [0, 0])[1]: n += key not in out[i]; out[i][key] = [round(v, 2), y]
    print("%-16s %3d countries  DEU %s  KEN %s  COL %s" % (key, n, out["DEU"].get(key), out["KEN"].get(key), out["COL"].get(key)), flush=True)
heads = {k: [v[0], v[1], "United Nations, Global SDG Database" if v[2] == "un" else "World Bank, World Development Indicators"] for k, v in LIST.items()}
(ROOT / "game/data/circumstances.json").write_text('{"list": ' + json.dumps(heads) + ',\n"countries": {\n' + ",\n".join('"%s": %s' % (i, json.dumps(v, separators=(",", ":"))) for i, v in out.items()) + "\n}}\n")
