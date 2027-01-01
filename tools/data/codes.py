#!/usr/bin/env python3
"""Writes game/data/codes.json: the codes under which the approved sources of online mode keep each country.
{country: [two letters, United Nations number, 1 if the Inter-Parliamentary Union has a lower or only chamber]}. Online mode puts nothing else about the
country into a request."""
import json, pathlib, re, urllib.request
ROOT = pathlib.Path(__file__).resolve().parents[2]
def get(u):
    with urllib.request.urlopen(urllib.request.Request(u), timeout=120) as r: return r.read().decode("utf-8", "replace")
bank = {c["id"]: c["iso2Code"] for c in json.loads(get("https://api.worldbank.org/v2/country?format=json&per_page=400"))[1]} | {"TWN": "TW", "VAT": "VA", "XKX": "XK"}
chambers = {c["id"] for c in json.loads(get("https://api.data.ipu.org/v1/chambers?page%5Bsize%5D=400&fields=id"))["data"]}
countries = json.loads((ROOT / "game/data/countries.json").read_text())["countries"]
# The numbers come from the United Nations' own list of areas, matched by name.
areas = get("https://data.un.org/legacy/ws/rest/codelist/IAEG-SDGs/CL_AREA/latest")
plain = lambda t: re.sub(r"[^a-z]", "", t.lower().replace("&#39;", "'"))
number = {plain(n): c for c, n in re.findall(r'<(?:\w+:)?Code [^>]*?id="([^"]+)"[^>]*>.*?<(?:\w+:)?Name[^>]*>([^<]+)', areas, re.S) if c.isdigit()}
BY_HAND = {"PRK": "408", "KOR": "410", "COD": "180", "COG": "178", "CIV": "384", "TUR": "792", "GBR": "826", "USA": "840", "RUS": "643", "PSE": "275", "VEN": "862", "BOL": "68", "IRN": "364", "SYR": "760", "LAO": "418", "VNM": "704", "TZA": "834", "MDA": "498", "FSM": "583", "BRN": "96", "CZE": "203", "SWZ": "748", "MKD": "807", "CPV": "132", "TLS": "626", "BHS": "44", "GMB": "270", "NLD": "528", "VAT": "336", "KNA": "659", "LCA": "662", "VCT": "670", "STP": "678", "MMR": "104", "NRU": "520"}
out, missing = {}, []
for i in sorted(countries):
    n = BY_HAND.get(i) or number.get(plain(countries[i]["name"])) or number.get(plain(countries[i].get("official", ""))) or ""
    if not n: missing.append(i)
    out[i] = [bank.get(i, ""), n.lstrip("0"), int(bank.get(i, "") + "-LC01" in chambers)]
names = {c.lstrip("0"): n for n, c in number.items()}
print(len(out), "countries; no number:", missing)
print("check by hand:", {i: names.get(out[i][1]) for i in BY_HAND if i in out})
(ROOT / "game/data/codes.json").write_text(json.dumps(out, separators=(",", ":")).replace("],", "],\n") + "\n")
