#!/usr/bin/env python3
"""Downloads the published series the new core is built and fitted on, and packs the 196 countries of the game into raw.json.gz (committed, so that
build.py and fit.py can be repeated without a network). No value is typed in here: only series codes. Run again only to refresh the data."""
import concurrent.futures as cf, csv, gzip, io, json, pathlib, time, urllib.request
HERE = pathlib.Path(__file__).resolve().parent; ROOT = HERE.parent.parent
CACHE = ROOT / "tools/cache/core"; CACHE.mkdir(parents=True, exist_ok=True)
ISO = sorted(json.loads((ROOT / "game/data/countries.json").read_text())["countries"])
FROM = 1990
WB = {  # World Bank; number = source database, 2 = World Development Indicators
 "gdp": "NY.GDP.MKTP.CD", "gdp_ppp": "NY.GDP.MKTP.PP.CD", "gdp_real": "NY.GDP.MKTP.KD", "gdp_ppp_real": "NY.GDP.MKTP.PP.KD", "pop": "SP.POP.TOTL", "urban": "SP.URB.TOTL.IN.ZS",
 "cons": "NE.CON.PRVT.ZS", "gov_cons": "NE.CON.GOVT.ZS", "invest": "NE.GDI.FTOT.ZS", "capital_form": "NE.GDI.TOTL.ZS", "exports": "NE.EXP.GNFS.ZS", "imports": "NE.IMP.GNFS.ZS", "remit": "BX.TRF.PWKR.DT.GD.ZS",
 "invest_real": "NE.GDI.FTOT.KD", "income_tax": "GC.TAX.YPKG.RV.ZS", "goods_tax": "GC.TAX.GSRV.RV.ZS", "trade_tax": "GC.TAX.INTT.RV.ZS", "social_tax": "GC.REV.SOCL.ZS", "grants": "GC.REV.GOTR.ZS",
 "wages": "GC.XPN.COMP.CN", "gov_exp_lcu": "GC.XPN.TOTL.CN", "wages_share": "GC.XPN.COMP.ZS", "transfers_share": "GC.XPN.TRFT.ZS", "interest_share": "GC.XPN.INTP.ZS", "goods_share": "GC.XPN.GSRV.ZS", "gov_invest": "GC.NFN.TOTL.GD.ZS",
 "health_gov": "SH.XPD.GHED.GD.ZS", "health_all": "SH.XPD.CHEX.GD.ZS", "health_ext": "SH.XPD.EHEX.CH.ZS", "schools_gov": "SE.XPD.TOTL.GD.ZS", "milex": "MS.MIL.XPND.GD.ZS",
 "doctors": "SH.MED.PHYS.ZS", "nurses": "SH.MED.NUMW.P3", "ptr_primary": "SE.PRM.ENRL.TC.ZS", "ptr_secondary": "SE.SEC.ENRL.TC.ZS", "enrol_primary": "SE.PRM.ENRR", "enrol_secondary": "SE.SEC.ENRR", "enrol_tertiary": "SE.TER.ENRR",
 "out_primary": "SE.PRM.UNER.ZS", "child_deaths": "SH.DYN.MORT", "adult_m": "SP.DYN.AMRT.MA", "adult_f": "SP.DYN.AMRT.FE", "life": "SP.DYN.LE00.IN", "births": "SP.DYN.TFRT.IN", "water": "SH.H2O.BASW.ZS", "power": "EG.ELC.ACCS.ZS",
 "homicides": "VC.IHR.PSRC.P5", "road_deaths": "SH.STA.TRAF.P5", "dust": "EN.ATM.PM25.MC.M3", "smoking": "SH.PRV.SMOK", "literacy": "SE.ADT.LITR.ZS",
 "unemployment": "SL.UEM.TOTL.ZS", "youth_unemployment": "SL.UEM.1524.ZS", "active": "SL.TLF.CACT.ZS", "employed": "SL.EMP.TOTL.SP.ZS", "self": "SL.EMP.SELF.ZS", "farming": "SL.AGR.EMPL.ZS",
 "poverty": "SI.POV.DDAY", "gini": "SI.POV.GINI", "q1": "SI.DST.FRST.20", "q2": "SI.DST.02ND.20", "q3": "SI.DST.03RD.20", "q4": "SI.DST.04TH.20", "q5": "SI.DST.05TH.20",
 "inflation": "FP.CPI.TOTL.ZG", "debt_ext_public": "DT.DOD.DPPG.CD", "service_ext_public": "DT.TDS.DPPG.CD", "oil_rent": "NY.GDP.TOTL.RT.ZS", "lending_rate": "FR.INR.LEND"}
# For the second milestone: money, banks, know-how. All from 1990; what may be looked at says docs/core/validation.md.
WB2 = {"dollar": "PA.NUS.FCRF", "reer": "PX.REX.REER", "credit": "FS.AST.PRVT.GD.ZS", "bank_capital": "FB.BNK.CAPA.ZS", "bad_loans": "FB.AST.NPER.ZS", "deposit_rate": "FR.INR.DPST", "money": "FM.LBL.BMNY.GD.ZS", "deflator": "NY.GDP.DEFL.KD.ZG",
 "research": "GB.XPD.RSDV.GD.ZS", "patents": "IP.PAT.RESD", "researchers": "SP.POP.SCIE.RD.P6", "internet": "IT.NET.USER.ZS", "mobiles": "IT.CEL.SETS.P2", "phones": "IT.MLT.MAIN.P2", "high_tech": "TX.VAL.TECH.MF.ZS", "foreign_invest": "BX.KLT.DINV.WD.GD.ZS",
 "reserves": "FI.RES.TOTL.CD", "fuel_exports": "TX.VAL.FUEL.ZS.UN", "farm_share": "NV.AGR.TOTL.ZS", "factory_share": "NV.IND.MANF.ZS", "energy_use": "EG.USE.PCAP.KG.OE"}
WB2_OTHER = {"bank_crisis": ("GFDD.OI.19", 32), "credit_deep": ("GFDD.DI.14", 32), "bank_state": ("GFDD.EI.08", 32), "state_claims": ("GFDD.DI.06", 32)}
WB_OTHER = {"wgi_integrity": ("GOV_WGI_CC.EST", 3), "wgi_effect": ("GOV_WGI_GE.EST", 3), "wgi_order": ("GOV_WGI_PV.EST", 3), "wgi_law": ("GOV_WGI_RL.EST", 3), "wgi_integrity_se": ("GOV_WGI_CC.SE", 3), "wgi_order_se": ("GOV_WGI_PV.SE", 3),

 "school_years": ("HD.HCI.EYRS", 63), "test_scores": ("HD.HCI.HLOS", 63), "school_life": ("SE.SCH.LIFE", 12)}
IMF = ["NGDP_RPCH", "PCPIPCH", "GGXWDG_NGDP", "GGXCNL_NGDP", "NGDPD", "PPPGDP", "LUR", "LP", "BCA_NGDPD", "GGR_G01_GDP_PT", "G_X_G01_GDP_PT", "GGXWDN_G01_GDP_PT", "rev", "exp", "prim_exp", "ie", "pb"]


def get(url, tries=4):
    for k in range(tries):
        try:
            with urllib.request.urlopen(url, timeout=240) as r: return r.read()
        except Exception as e:
            if k == tries - 1: raise RuntimeError(f"{url[:110]}: {e}")
            time.sleep(4 * (k + 1))


def kept(name, url):
    f = CACHE / name
    if not f.exists(): f.write_bytes(get(url))
    return f.read_bytes()


NAMED = {"Taiwan, China": "TWN", "Kosovo": "XKX"}
def wb(k, code, src):
    first = 1970 if k in ("invest_real", "gdp_real") else FROM
    d = json.loads(kept(f"wb_{k}.json", f"https://api.worldbank.org/v2/country/all/indicator/{code}?format=json&per_page=30000&date={first}:2025&source={src}"))
    if len(d) < 2 or d[1] is None: (CACHE / f"wb_{k}.json").unlink(); raise SystemExit(f"nothing for {k}: {str(d)[:150]}")
    assert d[0]["pages"] == 1, k
    out = {}
    for r in d[1]:
        iso = NAMED.get(r["country"]["value"]) or r["countryiso3code"]
        if r["value"] is not None and iso in ISO: out.setdefault(iso, {})[r["date"]] = float(f"{r['value']:.6g}")
    return k, out


# Bills of states that were not paid, put off or struck off: World Bank, International Debt Statistics (borrowers of the Bank only)
IDS = {"late_principal_states": "DT.AXA.OFFT.CD", "late_principal_private": "DT.AXA.PRVT.CD", "late_interest_states": "DT.IXA.OFFT.CD", "late_interest_private": "DT.IXA.PRVT.CD", "put_off": "DT.TXR.DPPG.CD", "struck_off": "DT.DSF.DPPG.CD", "forgiven": "DT.DFR.DPPG.CD"}
def ids(k, code):
    f = CACHE / f"ids_{k}.json"
    if not f.exists():
        rows = []; page = 1
        while True:
            d = json.loads(get(f"https://api.worldbank.org/v2/sources/6/country/all/series/{code}/counterpart-area/WLD/time/all?format=json&per_page=15000&page={page}")); rows += [[{v["concept"]: v["id"] for v in r["variable"]}, r["value"]] for r in d["source"]["data"] if r["value"] is not None]
            if page >= d["pages"]: break
            page += 1
        f.write_text(json.dumps(rows))
    out = {}
    for v, x in json.loads(f.read_text()):
        y = v["Time"].strip("YR")
        if v["Country"] in ISO and y.isdigit() and int(y) >= FROM: out.setdefault(v["Country"], {})[y] = float(f"{x:.6g}")
    return k, out


def imf(code):
    d = json.loads(kept(f"imf_{code}.json", f"https://www.imf.org/external/datamapper/api/v1/{code}"))["values"][code]
    alias = {"UVK": "XKX", "WBG": "PSE"}
    return "imf_" + code, {alias.get(c, c): {y: float(f"{v:.6g}") for y, v in s.items() if int(y) >= FROM and v is not None} for c, s in d.items() if alias.get(c, c) in ISO}


WPP = "https://population.un.org/wpp/assets/Excel%20Files/1_Indicator%20(Standard)/CSV_FILES/WPP2024_"
def wpp_rows(name):
    return csv.DictReader(io.TextIOWrapper(gzip.GzipFile(fileobj=io.BytesIO(kept(name + ".csv.gz", WPP + name + ".csv.gz"))), "utf-8-sig"))
def people():
    """United Nations, World Population Prospects 2024: heads by age group and sex at 1 January (mean of two mid-years), deaths and births by age."""
    years = {1990, 1995, 1999, 2000, 2005, 2009, 2010, 2015, 2016, 2019, 2020, 2021, 2025, 2026}; pop = {}
    for r in wpp_rows("PopulationByAge5GroupSex_Medium"):
        iso = r["ISO3_code"]
        if iso in ISO and int(r["Time"]) in years and r["Variant"] == "Medium":
            p = pop.setdefault(iso, {}).setdefault(r["Time"], {}); p[int(r["AgeGrpStart"])] = [float(r["PopFemale"] or 0), float(r["PopMale"] or 0)]
    return {c: {y: [v for _, v in sorted(a.items())] for y, a in t.items()} for c, t in pop.items()}
def births():
    out = {}
    for r in wpp_rows("Fertility_by_Age5"):
        if r["ISO3_code"] in ISO and r["Time"] in ("2000", "2010", "2025") and r["Variant"] == "Medium": out.setdefault(r["ISO3_code"], {}).setdefault(r["Time"], []).append([int(r["AgeGrpStart"]), float(r["ASFR"])])
    return {c: {y: [v for _, v in sorted(a)] for y, a in t.items()} for c, t in out.items()}
def deaths(name, years):
    out = {}
    for r in wpp_rows(name):
        if r["ISO3_code"] in ISO and r["Time"] in years and r["Sex"] == "Total" and r["Variant"] == "Medium": out.setdefault(r["ISO3_code"], {}).setdefault(r["Time"], []).append([int(r["AgeGrpStart"]), float(r["mx"])])
    return {c: {y: [float(f"{v:.5g}") for _, v in sorted(a)] for y, a in t.items()} for c, t in out.items()}


def owid(slug, name):
    rows = list(csv.reader(io.StringIO(kept(f"owid_{name}.csv", f"https://ourworldindata.org/grapher/{slug}.csv").decode()))); out = {}
    for r in rows[1:]:
        iso = {"OWID_KOS": "XKX"}.get(r[1], r[1])
        if iso in ISO and r[3]: out.setdefault(iso, {})[r[2]] = float(r[3])
    return name, out
def sdg(code, name, keep=lambda d: True):
    """United Nations, Global SDG Database."""
    out = {}; codes = json.loads((ROOT / "game/data/codes.json").read_text()) ; page = 1
    f = CACHE / f"sdg_{name}.json"
    if not f.exists():
        rows = []
        while True:
            d = json.loads(get(f"https://unstats.un.org/SDGAPI/v1/sdg/Series/Data?seriesCode={code}&pageSize=10000&page={page}")); rows += [[r["geoAreaCode"], r["timePeriodStart"], r["value"], r["dimensions"]] for r in d["data"]]
            if page >= d["totalPages"]: break
            page += 1
        f.write_text(json.dumps(rows))
    num = {str(int(v)): k for k, v in M49.items()}
    for a, y, v, dim in json.loads(f.read_text()):
        iso = num.get(str(int(a)))
        try: v = float(v)
        except (TypeError, ValueError): continue
        if iso and keep(dim): out.setdefault(iso, {})[str(int(y))] = v
    return name, out
M49 = {}
def numbers():
    for r in wpp_rows("Demographic_Indicators_Medium"):
        if r["ISO3_code"] in ISO: M49.setdefault(r["ISO3_code"], r["LocID"])


def main():
    raw = {}
    with cf.ThreadPoolExecutor(6) as pool:
        jobs = [pool.submit(wb, k, c, 2) for k, c in WB.items()] + [pool.submit(wb, k, c, s) for k, (c, s) in {**WB_OTHER, **{k: (c, 2) for k, c in WB2.items()}, **WB2_OTHER}.items()] + [pool.submit(imf, c) for c in IMF] + [pool.submit(ids, k, c) for k, c in IDS.items()]
        for j in cf.as_completed(jobs):
            k, v = j.result(); raw[k] = v
    numbers()
    raw["people"] = people(); raw["births_by_age"] = births()
    raw["deaths_by_age"] = deaths("Life_Table_Abridged_Medium_1950-2023", ("2000", "2010", "2019", "2023"))
    extra = [lambda: owid("years-of-schooling", "attained"), lambda: owid("police-officers-per-1000-people", "police"), lambda: sdg("SL_EMP_GTOTL", "labour_share"),
             lambda: sdg("SG_XPD_PROT", "protection_share"), lambda: sdg("SL_TLF_CHLDEA", "child_work", lambda d: d.get("Sex", "BOTHSEX") == "BOTHSEX" and d.get("Age", "5-17") == "5-17"), lambda: sdg("SL_TLF_NEET", "idle_youth", lambda d: d.get("Sex") == "BOTHSEX"),
             lambda: sdg("SI_COV_BENFTS", "covered", lambda d: d.get("Sex", "BOTHSEX") == "BOTHSEX")  ]
    for e in extra:
        try: k, v = e(); raw[k] = v
        except Exception as x: print("  failed:", str(x)[:200])
    for k, v in sorted(raw.items()): print(f"{k:22s} {len(v):4d} countries")
    with gzip.GzipFile(HERE / "raw.json.gz", "wb", mtime=0) as f: f.write(json.dumps({"retrieved": time.strftime("%Y-%m-%d"), "series": raw}, sort_keys=True, separators=(",", ":")).encode())


if __name__ == "__main__": main()
