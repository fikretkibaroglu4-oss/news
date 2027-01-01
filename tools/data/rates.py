#!/usr/bin/env python3
"""Downloads the yearly average exchange rates of the five currencies the game can show amounts in, and writes game/data/currencies.json.
World Bank, PA.NUS.FCRF: official rate, local currency per US dollar, period average. The year is that of the GDP figures the game starts from."""
import csv, datetime, io, json, pathlib, urllib.request, zipfile

YEAR = "2025"
URL = "https://api.worldbank.org/v2/en/indicator/PA.NUS.FCRF?downloadformat=csv"
SHOWN = [["USD", "$", "US dollar", "USA"], ["EUR", "€", "Euro", "EMU"], ["JPY", "¥", "Japanese yen", "JPN"], ["GBP", "£", "Pound sterling", "GBR"], ["CNY", "CN¥", "Chinese yuan", "CHN"]]

with urllib.request.urlopen(URL, timeout=90) as r:
    z = zipfile.ZipFile(io.BytesIO(r.read()))
rows = list(csv.reader(io.TextIOWrapper(z.open(next(n for n in z.namelist() if n.startswith("API"))), "utf-8-sig")))
head = next(r for r in rows if r and r[0] == "Country Name")
updated = next(r[1] for r in rows if r and r[0] == "Last Updated Date")
rate = {r[1]: float(r[head.index(YEAR)]) for r in rows if len(r) > 5 and r[1] in [s[3] for s in SHOWN]}
assert rate["USA"] == 1.0 and len(rate) == 5
out = {"year": YEAR, "title": "World Bank, official exchange rate, average of " + YEAR, "url": "https://data.worldbank.org/indicator/PA.NUS.FCRF", "updated": updated,
       "retrieved": datetime.date.today().isoformat(), "currencies": {s[0]: {"sign": s[1], "name": s[2], "per_dollar": round(rate[s[3]], 6)} for s in SHOWN}}
path = pathlib.Path(__file__).resolve().parents[2] / "game/data/currencies.json"
path.write_text(json.dumps(out, ensure_ascii=False, indent=1) + "\n")
print(path.read_text())
