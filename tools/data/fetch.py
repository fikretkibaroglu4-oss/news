#!/usr/bin/env python3
"""Downloads raw country data from primary sources into tools/cache/data. Prints one line per file.
No value is typed in here: only series codes, item ids found by label, and query text."""
import concurrent.futures as cf, datetime, json, pathlib, sys, time, urllib.parse, urllib.request
OUT = pathlib.Path(__file__).resolve().parent.parent / "cache/data"; OUT.mkdir(parents=True, exist_ok=True)
UA = "data-pipeline/1.0 AI-Scraper (84ade25)"
START = "2026-01-01"
WB = {  # World Bank WDI
 "gdp":"NY.GDP.MKTP.CD","growth":"NY.GDP.MKTP.KD.ZG","inflation":"FP.CPI.TOTL.ZG","unemployment_ilo":"SL.UEM.TOTL.ZS","debt":"GC.DOD.TOTL.GD.ZS",
 "balance":"GC.NLD.TOTL.GD.ZS","milex":"MS.MIL.XPND.GD.ZS","population":"SP.POP.TOTL","pop_growth":"SP.POP.GROW","openness":"NE.TRD.GNFS.ZS",
 "oil_rents":"NY.GDP.PETR.RT.ZS","gas_rents":"NY.GDP.NGAS.RT.ZS","energy_imports":"EG.IMP.CONS.ZS"}
WGI = {"stability":"GOV_WGI_PV.EST","integrity":"GOV_WGI_CC.EST","freedom":"GOV_WGI_VA.EST"}
IMF = {"growth":"NGDP_RPCH","inflation":"PCPIPCH","unemployment":"LUR","debt":"GGXWDG_NGDP","balance":"GGXCNL_NGDP","gdp":"NGDPD","population":"LP"}
# States: items holding an ISO 3166-1 alpha-3 code, plus Kosovo by its user-assigned code.
STATE = '{ ?c wdt:P298 ?iso . FILTER(STRLEN(?iso)=3) } UNION { ?c wdt:P31 wd:Q3624078 ; wdt:P297 "XK" . BIND("XKX" AS ?iso) } '
Q = {
 "capital": f'SELECT ?iso ?c ?v ?vLabel ?start ?end ?rank WHERE {{ {STATE} ?c p:P36 ?s . ?s ps:P36 ?v ; wikibase:rank ?rank . OPTIONAL{{?s pq:P580 ?start}} OPTIONAL{{?s pq:P582 ?end}} SERVICE wikibase:label {{ bd:serviceParam wikibase:language "en" }} }}',
 "head_of_state": f'SELECT ?iso ?v ?vLabel ?start ?end ?rank WHERE {{ {STATE} ?c p:P35 ?s . ?s ps:P35 ?v ; wikibase:rank ?rank . OPTIONAL{{?s pq:P580 ?start}} OPTIONAL{{?s pq:P582 ?end}} FILTER(!BOUND(?end) || ?end > "{START}T00:00:00Z"^^xsd:dateTime) SERVICE wikibase:label {{ bd:serviceParam wikibase:language "en" }} }}',
 "head_of_government": f'SELECT ?iso ?v ?vLabel ?start ?end ?rank WHERE {{ {STATE} ?c p:P6 ?s . ?s ps:P6 ?v ; wikibase:rank ?rank . OPTIONAL{{?s pq:P580 ?start}} OPTIONAL{{?s pq:P582 ?end}} FILTER(!BOUND(?end) || ?end > "{START}T00:00:00Z"^^xsd:dateTime) SERVICE wikibase:label {{ bd:serviceParam wikibase:language "en" }} }}',
 "government": f'SELECT ?iso ?v ?vLabel ?end WHERE {{ {STATE} ?c p:P122 ?s . ?s ps:P122 ?v . OPTIONAL{{?s pq:P582 ?end}} SERVICE wikibase:label {{ bd:serviceParam wikibase:language "en" }} }}',
 "members": f'SELECT ?iso ?org ?orgLabel ?start ?end ?role WHERE {{ VALUES ?l {{ "United Nations"@en "NATO"@en "European Union"@en "African Union"@en "Association of Southeast Asian Nations"@en "ASEAN"@en "Arab League"@en "Gulf Cooperation Council"@en "Cooperation Council for the Arab States of the Gulf"@en "Collective Security Treaty Organization"@en "Shanghai Cooperation Organisation"@en "BRICS"@en "Caribbean Community"@en "Mercosur"@en "Economic Community of West African States"@en "OPEC"@en "Commonwealth of Nations"@en "Group of Seven"@en "G7"@en "Eurasian Economic Union"@en "Organisation of Islamic Cooperation"@en "Pacific Islands Forum"@en "Alliance of Sahel States"@en "Organization of American States"@en }} ?org rdfs:label ?l . {STATE} ?c p:P463 ?s . ?s ps:P463 ?org ; wikibase:rank ?r . FILTER(?r != wikibase:DeprecatedRank) OPTIONAL{{?s pq:P580 ?start}} OPTIONAL{{?s pq:P582 ?end}} OPTIONAL{{?s pq:P2868 ?rl . ?rl rdfs:label ?role . FILTER(LANG(?role)="en")}} SERVICE wikibase:label {{ bd:serviceParam wikibase:language "en" }} }}',
 "landlocked": f'SELECT DISTINCT ?iso WHERE {{ ?k rdfs:label "landlocked country"@en . {STATE} ?c wdt:P31 ?k }}',
 "elections": f'SELECT ?iso ?e ?eLabel ?kLabel ?date WHERE {{ {STATE} ?e wdt:P17 ?c ; wdt:P585 ?date ; wdt:P31 ?k . ?k wdt:P279* wd:Q40231 . FILTER(?date >= "2018-01-01T00:00:00Z"^^xsd:dateTime && ?date < "{START}T00:00:00Z"^^xsd:dateTime) ?e rdfs:label ?eLabel . FILTER(LANG(?eLabel)="en") FILTER(REGEX(?eLabel,"presidential|parliamentary|general|legislative|federal|Knesset|Folketing|Riksdag","i")) ?k rdfs:label ?kLabel . FILTER(LANG(?kLabel)="en") }}',
 "nuclear": f'SELECT DISTINCT ?iso ?kLabel WHERE {{ ?k rdfs:label ?kLabel . FILTER(?kLabel IN ("nuclear-weapon state"@en,"nuclear power"@en,"nuclear weapons state"@en,"state with nuclear weapons"@en,"list of states with nuclear weapons"@en)) {STATE} {{ ?c wdt:P31 ?k }} UNION {{ ?k wdt:P527 ?c }} UNION {{ ?c wdt:P1552 ?k }} }}',
 "wars": f'SELECT DISTINCT ?w ?wLabel ?iso ?start ?end WHERE {{ ?w wdt:P31/wdt:P279* wd:Q198 ; wdt:P580 ?start . OPTIONAL{{?w wdt:P582 ?end}} FILTER(?start < "{START}T00:00:00Z"^^xsd:dateTime && ?start > "1990-01-01T00:00:00Z"^^xsd:dateTime) FILTER(!BOUND(?end) || ?end >= "{START}T00:00:00Z"^^xsd:dateTime) {STATE} ?w wdt:P710 ?c . ?w rdfs:label ?wLabel . FILTER(LANG(?wLabel)="en") }}',
}
def get(url, accept="application/json"):
    for n in range(4):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": UA, "Accept": accept}), timeout=90) as r: return json.load(r)
        except Exception as e:
            err = e; time.sleep(3 * (n + 1))
    raise RuntimeError(f"{url[:120]}: {err}")
def save(name, url, payload):
    (OUT / f"{name}.json").write_text(json.dumps({"url": url, "retrieved": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%MZ"), "data": payload}))
    return name, len(json.dumps(payload))
def wb(k, code, src=2):
    u = f"https://api.worldbank.org/v2/country/all/indicator/{code}?format=json&per_page=20000&date=2014:2025&source={src}"
    d = get(u); assert d[0]["pages"] == 1
    return save(("wgi_" if src == 3 else "wb_") + k, u, {"updated": d[0]["lastupdated"], "rows": [[r["countryiso3code"], int(r["date"]), r["value"]] for r in d[1] if r["value"] is not None and r["countryiso3code"]]})
def imf(k, code):
    u = f"https://www.imf.org/external/datamapper/api/v1/{code}"; d = get(u)["values"][code]
    return save("imf_" + k, u, {c: {y: v for y, v in s.items() if 2014 <= int(y) <= 2025} for c, s in d.items()})   # later years are forecasts: dropped here
def wd(k, q):
    d = get("https://query.wikidata.org/sparql?" + urllib.parse.urlencode({"query": q, "format": "json"}), "application/sparql-results+json")
    return save("wd_" + k, "https://query.wikidata.org/", [{a: b["value"].replace("http://www.wikidata.org/entity/", "") for a, b in r.items()} for r in d["results"]["bindings"]])
if __name__ == "__main__":
    only = sys.argv[1:]
    jobs = [(wb, k, c) for k, c in WB.items()] + [(wb, k, c, 3) for k, c in WGI.items()] + [(imf, k, c) for k, c in IMF.items()]
    slow = [(wd, k, q) for k, q in Q.items()]
    pick = lambda js: [j for j in js if not only or any(o in (j[0].__name__ + "_" + j[1]) for o in only)]
    def run(j):
        try: return j[0](*j[1:])
        except Exception as e: return (f"FAILED {j[0].__name__}_{j[1]}", str(e)[:160])
    with cf.ThreadPoolExecutor(6) as a, cf.ThreadPoolExecutor(3) as b:
        res = [a.submit(run, j) for j in pick(jobs)] + [b.submit(run, j) for j in pick(slow)]
        bad = 0
        for f in res:
            r = f.result(); bad += r[0].startswith("FAILED"); print(*r)
    sys.exit(bad > 0)
