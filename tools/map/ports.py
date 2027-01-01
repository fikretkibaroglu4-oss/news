#!/usr/bin/env python3
"""Which cities in game/data/world.json have a sea port: Natural Earth 5.1.1 ports (public domain) within 40 km. Writes the list "ports" there.
Where no large city has one, the country's main port is named below. The nearest port would do for the map, but it is often in another country."""
import json, math, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
URL = "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/v5.1.1/geojson/ne_10m_ports.geojson"
ports = [(f["properties"]["name"], *f["geometry"]["coordinates"][:2]) for f in json.load(urllib.request.urlopen(URL, timeout=60))["features"]]
path = ROOT / "game/data/world.json"
text = path.read_text()
world = json.loads(text)
countries = json.loads((ROOT / "game/data/countries.json").read_text())
countries = countries.get("countries", countries)


def km(a, b):
    x = math.radians(a[0] - b[0]) * math.cos(math.radians((a[1] + b[1]) / 2)); y = math.radians(a[1] - b[1])
    return 6371 * math.hypot(x, y)


cities = {i: world["cities"].get(i, []) + [[c["capital"], *c["capital_at"]]] for i, c in countries.items() if c.get("capital_at")}
MAIN = {"MYS": ["Port Klang", 101.39, 3.0], "TZA": ["Dar es Salaam", 39.29, -6.83], "SYR": ["Latakia", 35.77, 35.52], "KOR": ["Busan", 129.04, 35.1], "PRK": ["Nampo", 125.4, 38.73], "CRI": ["Limón", -83.03, 9.99],
    "NIC": ["Corinto", -87.17, 12.48], "COG": ["Pointe-Noire", 11.86, -4.78], "COD": ["Matadi", 13.46, -5.82], "UKR": ["Odesa", 30.74, 46.49], "NAM": ["Walvis Bay", 14.5, -22.94], "LTU": ["Klaipėda", 21.13, 55.71],
    "GEO": ["Batumi", 41.65, 41.65], "ROU": ["Constanța", 28.65, 44.17], "POL": ["Gdańsk", 18.65, 54.37], "ERI": ["Massawa", 39.46, 15.61], "IRQ": ["Umm Qasr", 47.93, 30.03], "IRN": ["Bandar Abbas", 56.28, 27.18],
    "CIV": ["Abidjan", -4.02, 5.28], "HRV": ["Rijeka", 14.44, 45.33], "SVN": ["Koper", 13.73, 45.55], "BGR": ["Varna", 27.91, 43.2], "SLV": ["Acajutla", -89.83, 13.59], "GTM": ["Puerto Barrios", -88.59, 15.73],
    "BRN": ["Muara", 115.07, 5.03], "MNE": ["Bar", 19.1, 42.1], "HND": ["Puerto Cortés", -87.95, 15.84], "JOR": ["Aqaba", 35.0, 29.53], "CMR": ["Douala", 9.7, 4.05], "BLZ": ["Belize City", -88.2, 17.48], "MDG": ["Toamasina", 49.42, -18.16]}
CAPITAL = {"CUB", "TLS", "GNQ", "SYC", "KIR", "MHL", "LCA", "STP", "TON", "SLB", "TUV"}   # the capital is the port
out = {}
for i, c in countries.items():
    if not c.get("coastal") or i not in cities: continue
    near = [x for x in cities[i] if any(km(x[1:], p[1:]) < 40 for p in ports)]
    if not near:
        near = [MAIN[i]] if i in MAIN else cities[i][-1:] if i in CAPITAL else []
        if not near: print(i, "has no port in the game")
    if near: out[i] = near
world["ports"] = out
if __import__("sys").argv[1:] != ["--dry"]: path.write_text(json.dumps(world, ensure_ascii=False, separators=(",", ":")) + ("\n" if text.endswith("\n") else ""))
