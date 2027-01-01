#!/usr/bin/env python3
"""Downloads raw country data from primary sources into tools/cache/data. Prints one line per file.
No value is typed in here: only series codes, item ids found by label, and query text."""
import csv, io
import hashlib, concurrent.futures as cf, csv, datetime, io, json, pathlib, subprocess, sys, time, urllib.error, urllib.parse, urllib.request, zipfile
OUT = pathlib.Path(__file__).resolve().parent.parent / "cache/data"; OUT.mkdir(parents=True, exist_ok=True)
UA = "data-pipeline/1.0 AI-Scraper (84ade25)"
START = "2026-01-01"
WB = {  # World Bank WDI
 "gdp":"NY.GDP.MKTP.CD","growth":"NY.GDP.MKTP.KD.ZG","inflation":"FP.CPI.TOTL.ZG","unemployment_ilo":"SL.UEM.TOTL.ZS","debt":"GC.DOD.TOTL.GD.ZS",
 "balance":"GC.NLD.TOTL.GD.ZS","milex":"MS.MIL.XPND.GD.ZS","population":"SP.POP.TOTL","pop_growth":"SP.POP.GROW","openness":"NE.TRD.GNFS.ZS",
 "oil_rents":"NY.GDP.PETR.RT.ZS","gas_rents":"NY.GDP.NGAS.RT.ZS","energy_imports":"EG.IMP.CONS.ZS",
      # what standing policies start from
      "revenue": "GC.REV.XGRT.GD.ZS", "spending": "GC.XPN.TOTL.GD.ZS", "income_tax_share": "GC.TAX.YPKG.RV.ZS", "sales_tax_share": "GC.TAX.GSRV.RV.ZS", "interest_share": "GC.XPN.INTP.ZS", "transfers_share": "GC.XPN.TRFT.ZS", "wages_share": "GC.XPN.COMP.ZS",
      "investment": "GC.NFN.TOTL.GD.ZS", "health": "SH.XPD.GHED.GD.ZS", "schools": "SE.XPD.TOTL.GD.ZS", "research": "GB.XPD.RSDV.GD.ZS", "tariff": "TM.TAX.MRCH.WM.AR.ZS", "renewables": "EG.FEC.RNEW.ZS", "migrants": "SM.POP.TOTL.ZS", "homicides": "VC.IHR.PSRC.P5"}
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
ORGS = ["NATO", "European Union", "Collective Security Treaty Organization", "African Union", "ASEAN", "Arab League", "Cooperation Council for the Arab States of the Persian Gulf", "Shanghai Cooperation Organisation", "BRICS",
  "Caribbean Community", "Mercosur", "Economic Community of West African States", "Organization of the Petroleum Exporting Countries", "Commonwealth of Nations", "G7", "Eurasian Economic Union", "Organisation of Islamic Cooperation",
  "Pacific Islands Forum", "Alliance of Sahel States", "Organization of American States"]
def sparql(name, where, cols):
    """One query to the Wikidata query service. Countries come back as ISO codes, organisations are found by their label."""
    q = "SELECT DISTINCT " + " ".join("?" + c for c in cols) + " WHERE { " + where + ' SERVICE wikibase:label { bd:serviceParam wikibase:language "en,mul,fr,es". } }'
    time.sleep(5); d = get("https://query.wikidata.org/sparql?" + urllib.parse.urlencode({"query": q}), accept="application/sparql-results+json")["results"]["bindings"]
    return save(name, "https://query.wikidata.org/", [{k: v["value"][:10] if v.get("datatype", "").endswith("dateTime") else v["value"] for k, v in r.items()} for r in d])
def wikidata_offices():
    """Everyone with a dated claim to the top two offices that covers the start date."""
    return sparql("wikidata_offices", f"""VALUES (?prop ?kind) {{ (wdt:P1906 "head_of_state") (wdt:P1313 "head_of_government") }}
      ?c wdt:P297 ?iso ; ?prop ?office . ?p p:P39 ?st . ?st ps:P39 ?office ; pq:P580 ?s . OPTIONAL {{ ?st pq:P582 ?e }}
      FILTER(?s <= "{START}T00:00:00Z"^^xsd:dateTime && ?s > "1950-01-01T00:00:00Z"^^xsd:dateTime) FILTER(!BOUND(?e) || ?e > "{START}T00:00:00Z"^^xsd:dateTime)""", ["iso", "kind", "pLabel", "s", "e"])
def wikidata_members():
    """Membership as stated by the country and by the organisation."""
    return sparql("wikidata_members", "VALUES ?name { " + " ".join(f'"{o}"@en' for o in ORGS) + """ } ?o rdfs:label ?name .
      { ?c p:P463 ?st . ?st ps:P463 ?o } UNION { ?o p:P527 ?st . ?st ps:P527 ?c } ?c wdt:P297 ?iso .
      OPTIONAL { ?st pq:P580 ?s } OPTIONAL { ?st pq:P582 ?e } OPTIONAL { ?st pq:P2868|pq:P3831 ?role }""", ["name", "iso", "s", "e", "roleLabel"])
def wikidata_capitals():
    """Capitals in office on the start date, with where they lie."""
    return sparql("wikidata_capitals", f"""?c wdt:P297 ?iso ; p:P36 ?st . ?st ps:P36 ?city . ?city wdt:P625 ?at . MINUS {{ ?st wikibase:rank wikibase:DeprecatedRank }}
      OPTIONAL {{ ?st pq:P582 ?e }} OPTIONAL {{ ?st pq:P580 ?s }} ?st wikibase:rank ?rank . FILTER(!BOUND(?e) || ?e > "{START}T00:00:00Z"^^xsd:dateTime) FILTER(!BOUND(?s) || ?s < "{START}T00:00:00Z"^^xsd:dateTime)""", ["iso", "cityLabel", "at", "rank"])
def wikidata_votes():
    """Dates of presidential elections."""
    return sparql("wikidata_votes", f"""?type rdfs:label "presidential election"@en . ?el wdt:P31/wdt:P279* ?type ; wdt:P17 ?c ; wdt:P585 ?d . ?c wdt:P297 ?iso .
      FILTER(?d < "{START}T00:00:00Z"^^xsd:dateTime && ?d > "2000-01-01T00:00:00Z"^^xsd:dateTime)""", ["iso", "d"])
def ipu():
    """Dates of every parliamentary election and the length of each chamber's term."""
    base = "https://api.data.ipu.org/v1/"; val = lambda a, k: (a.get(k) or {}).get("value") if isinstance(a.get(k), dict) else a.get(k)
    votes, rule = {}, {}
    for e in get(base + "elections?page%5Bsize%5D=3500")["data"]:
        d = (val(e["attributes"], "election_date") or {}).get("from")
        if not d: continue
        chamber = val(e["attributes"], "chamber"); votes.setdefault(chamber, []).append(d[:10])
        parties = (val(e["attributes"], "name_of_parties_government") or {}).get("en", "")
        if d[:10] < START and parties and d[:10] >= rule.get(chamber, ("",))[0]: rule[chamber] = (d[:10], parties)
    out = {}
    for c in get(base + "chambers?page%5Bsize%5D=400")["data"]:
        a = c["attributes"]; t = [x["value"] for x in (a.get("parliamentary_term") or []) if x.get("value")]
        out[c["id"]] = {"kind": (val(a, "struct_parl_status") or {}).get("term"), "term": t[-1] if t else None, "elections": sorted(votes.get(c["id"], [])), "seats": val(a, "statutory_members_number"), "rule": rule.get(c["id"])}
    return save("ipu", base, out)
def wb_countries():
    u = "https://api.worldbank.org/v2/country?format=json&per_page=400"
    return save("wb_countries", u, {c["id"]: {"name": c["name"], "capital": c["capitalCity"], "at": [c["longitude"], c["latitude"]], "income": c["incomeLevel"]["value"]} for c in get(u)[1] if c["region"]["value"] != "Aggregates"})
def un_votes():
    """Where each country stands in General Assembly votes: one number per session, by the authors of the measure."""
    u = "https://raw.githubusercontent.com/evoeten/United-Nations-General-Assembly-Votes-and-Ideal-Points/master/Output/IdealpointestimatesAll_Apr2020.csv"
    with urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": UA}), timeout=60) as r: rows = list(csv.DictReader(io.StringIO(r.read().decode("latin-1"))))
    last = max(int(r["session"]) for r in rows)
    return save("un_votes", u, {"session": last, "points": {"SRB" if r["iso3c"] == "YUG" else r["iso3c"]: float(r["IdealPoint"]) for r in rows if int(r["session"]) == last}})
def factbook():
    """CIA World Factbook, public domain, as kept in JSON at github.com/factbook/factbook.json. Takes the last edition before the start date,
    so that nothing later can slip in. Text only: build.py reads the numbers out of it."""
    import html, re, tempfile
    u = "https://github.com/factbook/factbook.json"; out = {}
    tidy = lambda t: re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", html.unescape(t or ""))).strip()
    def texts(x):
        """{label: text} of a field, whether it holds one text or one for each year."""
        if not isinstance(x, dict): return {}
        return {k: tidy(v["text"]) for k, v in x.items() if isinstance(v, dict) and v.get("text") and k != "note"} | ({"": tidy(x["text"])} if x.get("text") else {})
    with tempfile.TemporaryDirectory() as t:
        git = lambda *a: subprocess.run(["git", "-C", t + "/f", *a], capture_output=True, text=True, check=True, timeout=300).stdout.strip()
        subprocess.run(["git", "clone", "-q", "--shallow-since=2025-11-01", u, t + "/f"], check=True, timeout=300)
        commit, day = git("log", "-1", "--until=" + START + "T00:00:00Z", "--format=%H %cs").split(); git("checkout", "-q", commit)
        for f in pathlib.Path(t, "f").glob("*/*.json"):
            d = json.loads(f.read_text()); g = d.get("Government", {}); x = g.get("Executive branch", {}); e = d.get("Economy", {}); m = d.get("Military and Security", {})
            tld = re.search(r"(?<![a-z])\.([a-z]{2})\b", d.get("Communications", {}).get("Internet country code", {}).get("text", ""))
            if not tld or not x and tld[1] != "ps": continue
            clean = lambda k: tidy(x.get(k, {}).get("text", ""))
            arms = texts(m.get("Military expenditures")); arms = {("range" if k == "" else k): v for k, v in arms.items()}
            houses = [texts(v) | {"kind": k} for k, v in g.items() if k.startswith("Legislative branch")]
            out[{"uk": "GB"}.get(tld[1], tld[1].upper())] = {"state": clean("chief of state"), "government": clean("head of government"), "how": clean("election/appointment process"), "last": clean("most recent election date"), "next": clean("expected date of next election"), "result": clean("election results"), "capital": texts(g.get("Capital")),
                "system": tidy(g.get("Government type", {}).get("text")), "money": tidy(e.get("Exchange rates", {}).get("Currency", {}).get("text")), "arms": arms, "forces": tidy(m.get("Military and security forces", {}).get("text")),
                "budget": texts(e.get("Budget")), "debt": texts(e.get("Public debt")), "jobless": texts(e.get("Unemployment rate")), "prices": texts(e.get("Inflation rate (consumer prices)")),
                "goods": tidy(e.get("Exports - commodities", {}).get("text")), "buyers": tidy(e.get("Exports - partners", {}).get("text")), "sellers": tidy(e.get("Imports - partners", {}).get("text")), "industries": tidy(e.get("Industries", {}).get("text")),
                "health": texts(d.get("People and Society", {}).get("Health expenditure")), "schools": texts(d.get("People and Society", {}).get("Education expenditure")), "houses": houses}
    return save("factbook", u + "/tree/" + commit, {"edition": day, "countries": out})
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
    for f in (wb_countries, ipu, un_votes, factbook, protocol, wikidata_offices, wikidata_members, wikidata_capitals, wikidata_votes, wikidata):
        if f.__name__ in only or not only and not (OUT / f"{'un_protocol' if f is protocol else f.__name__}.json").exists(): bad += run(f)
    sys.exit(bad > 0)
