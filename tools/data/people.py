#!/usr/bin/env python3
"""Parties with their leaders and published ideologies, and ministers, as they were on 1 January 2026, from Wikidata.
First run `people.py fetch` (slow: the service asks for pauses, and a stopped run goes on where it was), then `people.py`.
No name is typed in here. Writes game/data/people.json."""
import json, pathlib, sys, time, urllib.parse
from fetch import get, save, OUT
ROOT = pathlib.Path(__file__).resolve().parent.parent.parent; DAY = "2026-01-01T00:00:00Z"
COUNTRIES = json.loads((ROOT / "game/data/countries.json").read_text())["countries"]
RUNS = f'FILTER(!BOUND(?from) || ?from <= "{DAY}"^^xsd:dateTime) FILTER(!BOUND(?to) || ?to >= "{DAY}"^^xsd:dateTime)'
ALIVE = "FILTER NOT EXISTS { ?person wdt:P570 ?died . FILTER(?died < \"%s\"^^xsd:dateTime) }" % DAY
LABELS = 'SERVICE wikibase:label { bd:serviceParam wikibase:language "en,mul,es,fr,pt,de". }'
WHERE = {
 "parties": """SELECT DISTINCT ?iso ?party ?partyLabel ?short ?seats ?ended WHERE { VALUES ?iso { %(isos)s } ?c wdt:P298 ?iso . ?party wdt:P17 ?c ; wdt:P31/wdt:P279* wd:Q7278 .
   OPTIONAL { ?party wdt:P576 ?ended } OPTIONAL { ?party wdt:P1813 ?short } OPTIONAL { ?party wdt:P1410 ?seats } FILTER(!BOUND(?ended) || ?ended > "%(day)s"^^xsd:dateTime)
   FILTER EXISTS { ?party wdt:P1142|wdt:P488|wdt:P1410 ?any } %(labels)s }""",
 "ideology": """SELECT DISTINCT ?party ?kind ?ideaLabel WHERE { VALUES ?iso { %(isos)s } ?c wdt:P298 ?iso . ?party wdt:P17 ?c ; wdt:P31/wdt:P279* wd:Q7278 .
   { ?party wdt:P1142 ?idea BIND("ideology" AS ?kind) } UNION { ?party wdt:P1387 ?idea BIND("side" AS ?kind) } %(labels)s }""",
 "chairs": """SELECT DISTINCT ?party ?person ?personLabel ?from WHERE { VALUES ?iso { %(isos)s } ?c wdt:P298 ?iso . ?party wdt:P17 ?c ; wdt:P31/wdt:P279* wd:Q7278 ; p:P488 ?st . ?st ps:P488 ?person .
   MINUS { ?st wikibase:rank wikibase:DeprecatedRank } OPTIONAL { ?st pq:P580 ?from } OPTIONAL { ?st pq:P582 ?to } %(runs)s %(alive)s %(labels)s }""",
 "ministers": """SELECT DISTINCT ?iso ?post ?postLabel ?person ?personLabel ?from ?partyLabel WHERE { VALUES ?iso { %(isos)s } ?c wdt:P298 ?iso . ?post wdt:P1001|wdt:P17 ?c ; wdt:P31/wdt:P279* wd:Q83307 . ?person p:P39 ?st . ?st ps:P39 ?post ; pq:P580 ?from .
   OPTIONAL { ?st pq:P582 ?to } %(runs)s %(alive)s OPTIONAL { ?person wdt:P102 ?party } %(labels)s }""",
}

def ask(q):
    time.sleep(4)
    d = get("https://query.wikidata.org/sparql?" + urllib.parse.urlencode({"query": q}), accept="application/sparql-results+json", pause=20)["results"]["bindings"]
    return [{k: v["value"].replace("http://www.wikidata.org/entity/", "") for k, v in r.items()} for r in d]

def fetch(only=None, size=14):
    ids = sorted(COUNTRIES); part = OUT / "people_parts"; part.mkdir(exist_ok=True)
    for name, where in WHERE.items():
        for n in range(0, len(ids), size):
            kept = part / f"{name}_{n}.json"
            if kept.exists() or only and only != name: continue
            group = [ids[n:n + size]]
            rows = []
            while group:   # a group too large for the service is halved
                g = group.pop()
                try: rows += ask(where % {"isos": " ".join(f'"{i}"' for i in g), "day": DAY, "runs": RUNS, "alive": ALIVE, "labels": LABELS})
                except RuntimeError as e:
                    if len(g) == 1: print("  no answer for", name, g, e, flush=True)
                    else: group += [g[:len(g) // 2], g[len(g) // 2:]]
            kept.write_text(json.dumps(rows)); print(name, n, len(rows), flush=True)
        rows = [r for f in sorted(part.glob(f"{name}_*.json")) for r in json.loads(f.read_text())]
        print(*save("people_" + name, "https://query.wikidata.org/", rows))

if __name__ == "__main__" and sys.argv[1:2] == ["fetch"]: fetch(*sys.argv[2:3]); sys.exit()
