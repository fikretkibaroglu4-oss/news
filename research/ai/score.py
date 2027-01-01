#!/usr/bin/env python3
"""score.py RESULT.json ...: automatic scores by CRITERIA.md. With --judge FILE: also writes the cases the checks reject, shuffled and without model names.
--verdicts FILE: adds hand verdicts (id -> 1/0, 's' for a silent error that was judged wrong)."""
import json, pathlib, random, re, sys, hashlib
here = pathlib.Path(__file__).parent
args = sys.argv[1:]; judge = verd = None
if "--judge" in args: i = args.index("--judge"); judge = args[i + 1]; del args[i:i + 2]
if "--verdicts" in args: i = args.index("--verdicts"); verd = json.load(open(args[i + 1])); del args[i:i + 2]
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
todo = {}
for f in args:
    r = json.load(open(f)); line = ["%-22s" % pathlib.Path(f).stem]
    if "P" in r:
        n = len(r["P"]); line.append("P ranked %d both %d /%d" % (sum(x[3] > x[4] for x in r["P"]), sum(x[3] > 0 > x[4] for x in r["P"]), n))
    for part, cases, ok in (("X", X, xok), ("N", N, nok)):
        if part not in r: continue
        auto = hand = 0
        for c, x in zip(cases, r[part]):
            g = bool(ok(c, js(x[1]))); auto += g; k = key(part, x[0], x[1])
            if not g: todo[k] = (c, x[1])
            hand += g or bool(verd and verd.get(k) == 1)
        line.append("%s auto %d%s /%d" % (part, auto, " judged %d" % hand if verd else "", len(cases)))
    if "M" in r:
        cond = way = lose = nl = nw = 0
        for c, x in zip(M, r["M"]):
            o = js(x[1]) or {}; cond += o.get("condition") in c[1].split("|")
            if c[2]: nw += 1; way += o.get("change") == c[2] and o.get("condition") in c[1].split("|")
            if c[3]: nl += 1; lose += o.get("loses") in c[3].split("|")
        line.append("M cond %d/%d +way %d/%d loses %d/%d" % (cond, len(M), way, nw, lose, nl))
    if "G" in r: line.append("G %d/%d" % (sum((js(x[1]) or {}).get("category") in c[2].split("|") for c, x in zip(G, r["G"])), len(G)))
    if "C" in r:
        cl = [x[2] for x in r["C"] if x[1] == "clear"]; ak = [x[2] for x in r["C"] if x[1] == "ask"]
        line.append("C auc %.2f needless %d missed %d" % (sum((p > q) + 0.5 * (p == q) for p in cl for q in ak) / len(cl) / len(ak), sum(p <= 0 for p in cl), sum(q > 0 for q in ak)))
    if "pss_mb" in r: line.append("pss %d" % r["pss_mb"])
    print(" | ".join(line))
if judge:
    ks = sorted(k for k in todo if not (verd and k in verd)); random.Random(7).shuffle(ks)
    with open(judge, "w") as o:
        for k in sorted(ks, key=lambda k: (json.dumps(todo[k][0], sort_keys=True), ks.index(k))):
            c, t = todo[k]; o.write("%s\t%s\t%s\n" % (k, c["t"] + (" || draft " + "; ".join(" ".join(v for v in d.values() if v) for d in c["draft"]) if "draft" in c else "") + (" || table %s said %s" % (c["table"], c["said"]) if "table" in c else ""), re.sub(r'"[a-z_]+": "",? ?', "", t)))
