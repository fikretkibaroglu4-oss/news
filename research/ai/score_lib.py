"""The checks of score.py, for use elsewhere."""
import json, pathlib, re, hashlib
here = pathlib.Path(__file__).parent
def L(f): return json.load(open(here / (f + ".json")))
def js(t):
    try: return json.loads(t)
    except Exception: return None
def xok(c, o):
    if not isinstance(o, dict): return False
    if "kind" in c: return o.get("kind") in c["kind"].split("|")
    if o.get("kind") != "order": return False
    ms = o.get("measures", [])
    def hit(m, w): return all(re.search(v, " ".join(str(x) for q, x in m.items() if q != "do") if k == "any" else str(m.get(k, "")), re.I) if k != "do" else m.get("do") in v.split("|") for k, v in w.items())
    al = json.dumps(ms, ensure_ascii=False)
    return all(any(hit(m, w) for m in ms) for w in c.get("want", [])) and all(re.search(r, al, re.I) for r in c.get("all", [])) and not any(hit(m, w) for m in ms for w in c.get("no", []))
def nok(c, o):
    if not isinstance(o, dict) or o.get("move") not in c["move"].split("|"): return False
    for s in ("we", "they"):
        al = " ; ".join(o.get(s, []))
        if not all(re.search(r, al, re.I) for r in c.get(s, [])) or any(re.search(r, x, re.I) for r in c.get("no_" + s, []) for x in o.get(s, [])): return False
    return True
def key(part, t, out): return part + hashlib.sha1((t + out).encode()).hexdigest()[:8]
X, M, G, N = L("extract")["cases"], L("mechanism")["cases"], L("ground")["cases"], L("negotiate")["cases"]
