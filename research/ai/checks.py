#!/usr/bin/env python3
"""checks.py RESULT.json ... [--verdicts F]: can plain rules, without a model, tell the player that a reading is wrong? Two rules, written before looking at which cases they catch:
  lost      a content word of the message appears in no field
  invented  a field holds a content word or number that is neither in the message nor in the draft
Reported: of the wrong readings how many are flagged (caught), of the right ones how many are flagged needlessly."""
import json, re, sys, pathlib
import score_lib as sl
STOP = set("the a an of to for and or in on at by with from it its is are be been that this those these they them their we our you your who whoever what which if as than then not no nobody any all every each only but may must can will would more most least up out off do does did get gets give gives pay pays have has had let make makes put them there here once per into over under until unless between within while during one two three ten".split())
def words(t): return {re.sub(r"(ies|es|s|ing|ed|d)$", "", w) for w in re.findall(r"[a-z0-9]+", t.lower().replace(",", "")) if w not in STOP and (len(w) > 2 or w.isdigit())}
def flags(c, o):
    got = words(" ".join(str(v) for m in o.get("measures", []) for k, v in m.items() if k != "do")); msg = words(c["t"])
    draft = words(" ".join(str(v) for m in c.get("draft", []) for v in m.values()))
    near = lambda w, s: any(w == x or (len(w) > 4 and len(x) > 4 and w[:5] == x[:5]) for x in s)
    return [w for w in msg if not near(w, got)], [w for w in got if not near(w, msg | draft)]
if __name__ == "__main__":
    a = sys.argv[1:]; verd = {}
    if "--verdicts" in a: i = a.index("--verdicts"); verd = json.load(open(a[i + 1])); del a[i:i + 2]
    for f in a:
        r = json.load(open(f)); w = wf = g = gf = 0; silent = []
        for c, x in zip(sl.X, r.get("X", [])):
            o = sl.js(x[1]); 
            if "kind" in c or not o: continue
            ok = sl.xok(c, o) or verd.get(sl.key("X", x[0], x[1])) == 1; lost, inv = flags(c, o); fl = bool(lost or inv) or o.get("kind") != "order"
            if ok: g += 1; gf += fl
            else:
                w += 1; wf += fl
                if not fl: silent.append(x[0][:50])
        print("%-22s wrong %d, caught %d; right %d, flagged needlessly %d; wrong and unflagged: %s" % (pathlib.Path(f).stem, w, wf, g, gf, silent))
