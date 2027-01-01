"""Derive {sovereign name -> ISO3} from the Natural Earth attribute table and emit a mapshaper expression.
The default edition shows who controls an area. These rules follow UN-recognised borders instead where
Natural Earth splits an area off. Everything else is taken as drawn."""
import csv, json, sys
MERGE = {"SOL": "SOM",                 # Somaliland -> Somalia
         "CYN": "CYP", "CNM": "CYP",   # Northern Cyprus and the UN buffer zone -> Cyprus
         "KAB": "KAZ", "USG": "CUB", "BRI": "BRA", "KAS": "IND", "KOS": "XKX", "PSX": "PSE", "SAH": "ESH",
         "SPI": "ZZZ", "BRT": "ZZZ", "PGA": "ZZZ", "BJN": "ZZZ", "SER": "ZZZ", "SCR": "ZZZ"}   # no agreed owner: shown, not owned
rows = list(csv.DictReader(open(sys.argv[1], encoding="utf-8")))
groups = {}
for r in rows:
    if r["ADM0_A3"] not in MERGE: groups.setdefault(r["SOVEREIGNT"], []).append(r)
m = {}
for name, g in groups.items():
    home = g[0] if len(g) == 1 else next(r for r in g if r["ADM0_A3"] == r["ISO_A3_EH"] and r["ADM0_A3"][:2] == r["SOV_A3"][:2])
    m[name] = home["ISO_A3_EH"]
print('id = (%s)[ADM0_A3] || (%s)[SOVEREIGNT]; if (ADM0_A3=="RUS" && this.centroidX>32 && this.centroidX<36.8 && this.centroidY>44.2 && this.centroidY<46.3) id = "UKR"'   # Crimea -> Ukraine
      % (json.dumps(MERGE), json.dumps(m, ensure_ascii=False)))
