#!/usr/bin/env python3
"""judge.py list PART: every different reading of every case, without names, in random order, for the judge. judge.py add: verdicts from stdin ("key 0/1"). judge.py score PART: table.
Rule: right only if the law, offer or act built from this reading would be the one meant: who acts, who pays and who receives, number, time, condition, exception. Odd wording is fine; words copied in a wrong place are not. A foreign text that is only copied is wrong: the engine reads English."""
import sys, json, glob, hashlib, random, pathlib; sys.path.insert(0, "tests"); import dev, final; from read import back
V = pathlib.Path("results/verdicts.json"); J = json.load(open(V)) if V.exists() else {}
def old(r): return json.dumps({k: v for k, v in r.items() if k != "measures"} | {"measures": [{a: b for a, b in m.items() if b} for m in r.get("measures", [])]} if "measures" in r else r, ensure_ascii=False)
def show(r): return "(nothing)" if not r else old(r) if "measures" in r or "we" in r else back(r)
def key(i, t): return i + "-" + hashlib.sha1(t.encode()).hexdigest()[:5]
def rows(part):
    for f in sorted(glob.glob("results/r-*.json")):
        d = json.load(open(f))
        for k, R in d.items():
            if k.startswith(part + "/"): yield pathlib.Path(f).stem[2:] + "/" + k.split("/")[1], R
if sys.argv[1] == "list":
    part = sys.argv[2]; C = {c[0]: c for c in {"dev": dev, "final": final}[part].C}; U = {i: {} for i in C}
    for n, R in rows(part):
        for i, v in R.items(): t = show(v[0]); U[i][key(i, t)] = t
    for i, c in C.items():
        new = [(k, t) for k, t in U[i].items() if k not in J]
        if new: random.Random(3).shuffle(new); print("##", c[2], ">>", c[3], "\n   MEANT:", c[4]); [print("  ", k.split("-")[1], t) for k, t in new]
elif sys.argv[1] == "add":
    cur = ""
    for w in sys.stdin.read().split("\n"):
        w = w.split()
        if not w: continue
        J[w[0]] = int(w[1])
    json.dump(J, open(V, "w"), indent=0)
else:
    part = sys.argv[2]
    for n, R in rows(part):
        s = {}; C = {c[0]: c for c in {"dev": dev, "final": final}[part].C}; miss = 0
        for i, v in R.items():
            j = J.get(key(i, show(v[0]))); miss += j is None; s.setdefault(C[i][1], []).append(j or 0)
        ts = sorted(v[1] for v in R.values()); print(f"{n:28s} right {sum(map(sum, s.values())):2d} of {len(R)}", {k: f"{sum(v)}/{len(v)}" for k, v in s.items()}, f"median {ts[len(ts)//2]:.0f} s", f"NOT JUDGED {miss}" if miss else "")
