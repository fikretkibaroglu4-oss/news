"""Derive {sovereign name -> ISO3} from the Natural Earth attribute table and emit a mapshaper expression."""
import csv, json, sys
rows = list(csv.DictReader(open(sys.argv[1], encoding="utf-8")))
groups = {}
for r in rows: groups.setdefault(r["SOVEREIGNT"], []).append(r)
m = {}
for name, g in groups.items():
    home = g[0] if len(g) == 1 else next(r for r in g if r["ADM0_A3"] == r["ISO_A3_EH"] and r["ADM0_A3"][:2] == r["SOV_A3"][:2])
    m[name] = home["ISO_A3_EH"]
print('id = ADM0_A3=="KOS" ? "XKX" : ADM0_A3=="PSX" ? "PSE" : (%s)[SOVEREIGNT]' % json.dumps(m, ensure_ascii=False))
