#!/usr/bin/env python3
"""Finds the countries with compulsory military service and those with nuclear power stations, and writes them into game/data/content/measures.json,
so that nobody is offered the end of something that does not exist. CIA World Factbook (public domain), the edition the game's other facts use."""
import html, json, pathlib, re, subprocess, sys, tempfile, unicodedata
ROOT = pathlib.Path(__file__).resolve().parents[2]
D = json.loads((ROOT / "game/data/countries.json").read_text())
commit = D["sources"]["cia"]["url"].rsplit("/", 1)[1]
plain = lambda t: re.sub(r"[^a-z]", "", "".join(c for c in unicodedata.normalize("NFD", t.lower()) if unicodedata.category(c) != "Mn").replace("&", "and"))
tidy = lambda t: re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", html.unescape(t or ""))).strip()
ALSO = {"burma": "MMR", "koreasouth": "KOR", "koreanorth": "PRK", "congodemocraticrepublicofthe": "COD", "congorepublicofthe": "COG", "gambiathe": "GMB", "bahamasthe": "BHS", "turkeyturkiye": "TUR", "turkey": "TUR", "czechia": "CZE", "coteivoire": "CIV", "cotedivoire": "CIV", "westbank": "PSE", "holyseevaticancity": "VAT", "unitedstates": "USA", "caboverde": "CPV", "timorleste": "TLS", "eswatini": "SWZ", "northmacedonia": "MKD", "micronesiafederatedstatesof": "FSM"}
ids = {plain(c[k] if isinstance(c[k], str) else ""): i for i, c in D["countries"].items() for k in ("name", "official")} | ALSO
with tempfile.TemporaryDirectory() as t:
    for a in (["init", "-q"], ["fetch", "-q", "--depth", "1", "https://github.com/factbook/factbook.json", commit], ["checkout", "-q", "FETCH_HEAD"]):
        subprocess.run(["git", "-C", t, *a], check=True, timeout=300)
    serve, power, left, silent, told = {}, [], [], [], []
    for f in sorted(pathlib.Path(t).glob("*/*.json")):
        d = json.loads(f.read_text()); g = d.get("Government", {}).get("Country name", {})
        i = ids.get(plain(tidy(g.get("conventional short form", {}).get("text"))))  or ids.get(plain(tidy(g.get("conventional long form", {}).get("text"))))
        if not i: left.append(tidy(g.get("conventional short form", {}).get("text")) or f.name); continue
        words = tidy(d.get("Military and Security", {}).get("Military service age and obligation", {}).get("text"))
        if not words: silent.append(i)
        if re.search(r"compulsory|conscript|mandatory|obligat", words, re.I): serve[i] = words
        if d.get("Energy", {}).get("Nuclear energy"): told.append(i)
        n = tidy(json.dumps(d.get("Energy", {}).get("Nuclear energy", {}).get("Number of operational nuclear reactors", {}).get("text", "")))
        if re.search(r"[1-9]", n.split("(")[0]): power.append(i)
print("not matched:", left)
for i in sorted(serve): print(i, serve[i][:230])
print(len(power), sorted(power), "missing:", sorted(set(D["countries"]) - set(ids.values()))[:5])
# Read one by one in December 2025's edition: service that is suspended, never used, or unclear is left out.
IN_FORCE = """AGO ARE ARM AUT AZE BEN BLR BOL BRA CHE CHL CHN COL CPV CUB CYP DNK DZA EGY ERI EST FIN GEO GIN GNB GNQ GRC GTM IRN ISR KAZ KGZ KOR KWT LAO LTU LVA
MAR MDA MEX MLI MMR MNG MOZ NER NOR PRK PRY QAT RUS SDN SGP SLV SSD SWE TCD THA TJK TKM TUN TUR TWN UKR UZB VNM""".split()
assert set(IN_FORCE) <= set(serve), set(IN_FORCE) - set(serve)
# No assumption where the source is silent or unclear: it says nothing at all, or speaks of compulsion without saying whether it is in force.
unsure = sorted(set(silent) | set(D["countries"]) - set(ids.values()) | {i for i in serve if i not in IN_FORCE and not re.search(r"suspend|abolish|ended|no conscription|no compulsory|not conscript|voluntary|volunteer|discontinu|eliminat", serve[i], re.I)})
print("unsure:", {i: serve.get(i, "")[:160] for i in unsure})
if "--write" in sys.argv:
    p = ROOT / "game/data/content/measures.json"; s = p.read_text()
    for name, list_ in (("conscription", IN_FORCE), ("nuclear_power", sorted(power))):
        s = re.sub(r'("%s":\{)("in":\[[^\]]*\],)?' % name, lambda m: m[1] + '"in":%s,' % json.dumps(list_, separators=(",", ":")), s, count=1)
    s = re.sub(r'("nuclear_power":\{"in":\[[^\]]*\],)("none":\[[^\]]*\],)?', lambda m: m[1] + '"none":%s,' % json.dumps(sorted(set(told) - set(power)), separators=(",", ":")), s, count=1)   # it writes about reactors there, and of none in operation
    s = re.sub(r'("conscription":\{"in":\[[^\]]*\],)("unsure":\[[^\]]*\],)?', lambda m: m[1] + '"unsure":%s,' % json.dumps(unsure, separators=(",", ":")), s, count=1)
    json.loads(s); p.write_text(s)
