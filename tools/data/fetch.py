#!/usr/bin/env python3
"""Downloads raw country data from primary sources into tools/cache/data. Prints one line per file.
No value is typed in here: only series codes, item ids found by label, and query text."""
import hashlib, concurrent.futures as cf, csv, datetime, io, json, pathlib, subprocess, sys, time, urllib.error, urllib.parse, urllib.request, zipfile
OUT = pathlib.Path(__file__).resolve().parent.parent / "cache/data"; OUT.mkdir(parents=True, exist_ok=True)
UA = "data-pipeline/1.0 AI-Scraper (84ade25)"
START = "2026-01-01"
WB = {  # World Bank WDI
 "gdp":"NY.GDP.MKTP.CD","growth":"NY.GDP.MKTP.KD.ZG","inflation":"FP.CPI.TOTL.ZG","unemployment_ilo":"SL.UEM.TOTL.ZS","debt":"GC.DOD.TOTL.GD.ZS",
 "balance":"GC.NLD.TOTL.GD.ZS","milex":"MS.MIL.XPND.GD.ZS","population":"SP.POP.TOTL","pop_growth":"SP.POP.GROW","openness":"NE.TRD.GNFS.ZS",
 "oil_rents":"NY.GDP.PETR.RT.ZS","gas_rents":"NY.GDP.NGAS.RT.ZS","energy_imports":"EG.IMP.CONS.ZS"}
WGI = {"stability":"GOV_WGI_PV.EST","integrity":"GOV_WGI_CC.EST","freedom":"GOV_WGI_VA.EST"}
IMF = {"growth":"NGDP_RPCH","inflation":"PCPIPCH","unemployment":"LUR","debt":"GGXWDG_NGDP","balance":"GGXCNL_NGDP","gdp":"NGDPD","population":"LP"}
def get(url, accept="application/json", tries=4, pause=3):
    for n in range(tries):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": UA, "Accept": accept}), timeout=90) as r: return json.load(r)
        except urllib.error.HTTPError as e:   # the server says how long to wait; obey it
            err = e; after = e.headers.get("Retry-After", ""); wait = int(after) + 1 if after.isdigit() else pause * (n + 1)
            if e.code == 400: break
            if n + 1 < tries: print(f"  HTTP {e.code}, waiting {wait}s", flush=True); time.sleep(wait)
        except Exception as e:
            err = e; time.sleep(pause * (n + 1))
    raise RuntimeError(f"{url[:120]}: {err}")
def save(name, url, payload):
    (OUT / f"{name}.json").write_text(json.dumps({"url": url, "retrieved": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%MZ"), "data": payload}))
    return name, len(json.dumps(payload))
def wb(k, code, src=2):
    u = f"https://api.worldbank.org/v2/country/all/indicator/{code}?format=json&per_page=20000&date=2014:2025&source={src}"
    d = get(u); assert d[0]["pages"] == 1
    return save(("wgi_" if src == 3 else "wb_") + k, u, {"updated": d[0]["lastupdated"], "rows": [[iso, int(r["date"]), r["value"]] for r in d[1] if r["value"] is not None and (iso := r["countryiso3code"] or ISO_BY_NAME.get(r["country"]["value"]))]})
def imf(k, code):
    u = f"https://www.imf.org/external/datamapper/api/v1/{code}"; d = get(u)["values"][code]
    return save("imf_" + k, u, {c: {y: v for y, v in s.items() if 2014 <= int(y) <= 2025} for c, s in d.items()})   # later years are forecasts: dropped here
ISO_BY_NAME = {"Taiwan, China": "TWN"}   # the World Bank lists it without a code
# UN national accounts (SNAAMA), for what the World Bank and the IMF do not publish. Group 101: current USD, 102: constant 2015 USD.
UN = {"PRK":408,"CUB":192,"MCO":492,"LIE":438,"ERI":232,"VEN":862,"YEM":887,"SUR":740,"GUY":328,"LBR":430,"NGA":566,"BDI":108,"MMR":104,"AND":20,"JOR":400,"PNG":598,
      "SMR":674,"TKM":795,"SYR":760,"SSD":728,"BHS":44,"TTO":780,"MHL":584,"TUV":798,"NRU":520,"FSM":583,"PLW":585,"KNA":659,"ATG":28,"DMA":212,"GRD":308,"LCA":662,"VCT":670,"LAO":418,"JAM":388,"BRB":52}
def un(iso, code):
    out = {}
    for name, grp, cur in (("current", 101, "currID:USD;pcFlag:0"), ("constant", 102, "currID:USD;pcFlag:0")):
        u = f"https://data.un.org/legacy/Handlers/DownloadHandler.ashx?DataFilter=grID:{grp};{cur};crID:{code}&DataMartId=SNAAMA&Format=csv"
        with urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": UA}), timeout=60) as r: z = zipfile.ZipFile(io.BytesIO(r.read()))
        out[name] = [[r["Item"], int(r["Year"]), float(r["Value"])] for r in csv.DictReader(io.TextIOWrapper(z.open(z.namelist()[0]), "utf-8")) if r["Year"].isdigit() and int(r["Year"]) >= 2014]
    return save("un_" + iso, "https://data.un.org/legacy/Data.aspx?d=SNAAMA", out)
def api(**q):
    u = "https://www.wikidata.org/w/api.php?" + urllib.parse.urlencode({"action": "wbgetentities", "format": "json", "maxlag": 5, **q})
    kept = OUT / "wikidata_parts" / (hashlib.sha1(u.encode()).hexdigest() + ".json")   # a stopped run picks up where it was
    if kept.exists(): return json.loads(kept.read_text())
    time.sleep(20)   # a handful of requests, well apart, as Wikimedia asks of scripts
    d = get(u, tries=12, pause=30)["entities"]
    kept.parent.mkdir(exist_ok=True); kept.write_text(json.dumps(d))
    return d
KEEP = {"head_of_state": "P35", "head_of_government": "P6", "member_of": "P463", "hos_office": "P1906", "hog_office": "P1313", "instance_of": "P31"}
def claims(e, p):
    out = []
    for c in e.get("claims", {}).get(p, []):
        v = c["mainsnak"].get("datavalue", {}).get("value")
        if v is None or c["rank"] == "deprecated": continue
        q = c.get("qualifiers", {}); first = lambda k: next((x["datavalue"]["value"] for x in q.get(k, []) if "datavalue" in x), None)
        day = lambda k: (first(k) or {}).get("time", "+")[1:11]
        out.append({"v": v.get("id") or v.get("amount") or str(v), "start": day("P580"), "end": day("P582"), "rank": c["rank"], "role": (first("P2868") or first("P3831") or {}).get("id", ""), "sourced": any("P143" not in r["snaks"] for r in c.get("references", []))})
    return out
def wikidata():
    """Countries, then the offices, people and organisations they point to. Item ids come from Natural Earth."""
    qid = {}
    for r in csv.DictReader(open(OUT.parent / "map/wikidata.csv", encoding="utf-8")):
        if r["WIKIDATAID"].startswith("Q"): qid[r["WIKIDATAID"]] = r["ADM0_A3"]
    items, ids = {}, list(qid)
    for i in range(0, len(ids), 25):
        for q, e in api(ids="|".join(ids[i:i+25]), props="claims").items(): items[q] = {"iso": qid[q], **{k: claims(e, p) for k, p in KEEP.items()}}
        print("  countries", min(i + 25, len(ids)), flush=True)
    offices = sorted({c["v"] for x in items.values() for k in ("hos_office", "hog_office") for c in x[k]}); terms = {}
    for i in range(0, len(offices), 50):
        for q, e in api(ids="|".join(offices[i:i+50]), props="claims").items(): terms[q] = [c["v"] for c in claims(e, "P2097")]
    want = {c["v"] for x in items.values() for k in ("head_of_state", "head_of_government") for c in x[k] if not c["end"] or c["end"] > START}
    want |= {c["v"] for x in items.values() for c in x["member_of"]} | {c["role"] for x in items.values() for c in x["member_of"] if c["role"]}
    want = sorted(want); labels = {}
    for i in range(0, len(want), 50):
        for q, e in api(ids="|".join(want[i:i+50]), props="labels", languages="en|mul").items(): labels[q] = next((l["value"] for l in e.get("labels", {}).values()), q)
        print("  labels", min(i + 50, len(want)), flush=True)
    return save("wikidata", "https://www.wikidata.org/", {"countries": items, "labels": labels, "terms": terms})
def ipu():
    """Dates of every parliamentary election and the length of each chamber's term."""
    base = "https://api.data.ipu.org/v1/"; val = lambda a, k: (a.get(k) or {}).get("value") if isinstance(a.get(k), dict) else a.get(k)
    votes = {}
    for e in get(base + "elections?page%5Bsize%5D=3500")["data"]:
        d = (val(e["attributes"], "election_date") or {}).get("from")
        if d: votes.setdefault(val(e["attributes"], "chamber"), []).append(d[:10])
    out = {}
    for c in get(base + "chambers?page%5Bsize%5D=400")["data"]:
        a = c["attributes"]; t = [x["value"] for x in (a.get("parliamentary_term") or []) if x.get("value")]
        out[c["id"]] = {"kind": (val(a, "struct_parl_status") or {}).get("term"), "term": t[-1] if t else None, "elections": sorted(votes.get(c["id"], []))}
    return save("ipu", base, out)
def wb_countries():
    u = "https://api.worldbank.org/v2/country?format=json&per_page=400"
    return save("wb_countries", u, {c["id"]: {"name": c["name"], "capital": c["capitalCity"], "income": c["incomeLevel"]["value"]} for c in get(u)[1] if c["region"]["value"] != "Aggregates"})
def protocol():
    """UN Protocol list of heads of state and government, as text."""
    u = "https://www.un.org/dgacm/sites/www.un.org.dgacm/files/Documents_Protocol/hspmfmlist.pdf"
    with urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": UA}), timeout=60) as r: pdf = r.read()
    (OUT / "un_protocol.pdf").write_bytes(pdf)
    return save("un_protocol", u, subprocess.run(["pdftotext", "-layout", str(OUT / "un_protocol.pdf"), "-"], capture_output=True, text=True, check=True).stdout)
if __name__ == "__main__":
    # usage: fetch.py [name ...]   without names, fetches only what is not cached yet
    only = sys.argv[1:]
    def want(prefix, k): return any(o == prefix + k for o in only) if only else not (OUT / f"{prefix}{k}.json").exists()
    def run(f, *a):
        try: print(*f(*a), flush=True); return 0
        except Exception as e: print("FAILED", f.__name__, *a[:1], str(e)[-160:], flush=True); return 1
    jobs = [(wb, k, c) for k, c in WB.items() if want("wb_", k)] + [(wb, k, c, 3) for k, c in WGI.items() if want("wgi_", k)] + [(imf, k, c) for k, c in IMF.items() if want("imf_", k)] + [(un, k, c) for k, c in UN.items() if want("un_", k)]
    with cf.ThreadPoolExecutor(4) as pool: bad = sum(pool.map(lambda j: run(*j), jobs))
    for f in (wb_countries, ipu, protocol, wikidata):
        if f.__name__ in only or not only and not (OUT / f"{'un_protocol' if f is protocol else f.__name__}.json").exists(): bad += run(f)
    sys.exit(bad > 0)
