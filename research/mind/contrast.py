#!/usr/bin/env python3
"""contrast.py MODEL READINGS.json part/mode OUT.json: a reading is put beside its own near misses, made by rule (giver and receiver exchanged, duty and right exchanged, condition dropped, condition turned into exception, ...),
and a model says which version the message means, place averaged out. Two questions: does it repair more readings than it spoils, and is its certainty a usable sign of doubt (when to ask the player)?
With MIND_NEW=1 a decision model is the judge. Needs no knowledge of the message: the engine makes the alternatives from the structure alone."""
import sys, copy; from lib import *; import dev, final; from read import back, user
FL = {"must": "may", "may": "must_not", "must_not": "may", "need_not": "must", "state_does": "state_stops", "state_stops": "state_does"}
def near(r, talk):
    O = []
    def add(f):
        x = copy.deepcopy(r); 
        if f(x) is not False: b = back(x); O.append((b, x))
    for i, c in enumerate(r.get("clauses", [])[:3]):
        if talk: add(lambda x, i=i: x["clauses"][i].update(who="they" if c["who"] == "we" else "we"))
        else:
            add(lambda x, i=i: x["clauses"][i].update(mode=FL[c["mode"]]))
            if c.get("to"): add(lambda x, i=i: x["clauses"][i].update(who=c["to"], to=c["who"]))
            if c.get("paid_by") and c.get("to"): add(lambda x, i=i: x["clauses"][i].update(paid_by=c["to"], to=c["paid_by"]))
        if c.get("if"): add(lambda x, i=i: (x["clauses"][i].pop("if"), x["clauses"][i].update({"except": c["if"]})))
        if c.get("except"): add(lambda x, i=i: (x["clauses"][i].pop("except"), x["clauses"][i].update({"if": c["except"]})))
    if talk and len(r.get("clauses", [])) > 1: add(lambda x: [c.update(who="they" if c["who"] == "we" else "we") for c in x["clauses"]] and None)
    return O[:5]
if __name__ == "__main__":
    m = Mind(sys.argv[1]); D = json.load(open(sys.argv[2]))[sys.argv[3]]; part = sys.argv[3].split("/")[0]; O = {}; ch = 0
    for c in {"dev": dev, "final": final}[part].C:
        r = D[c[0]][0]
        if not r or not r.get("clauses"): O[c[0]] = [r, 0, 0]; continue
        t = time.time(); N = [(back(r), r)] + [x for x in near(r, c[1] == "talks") if x[0] != back(r)]
        p = m.pick("You check the record of what a head of government said. Choose the version that says what was meant: who gives, who gets, what is allowed or forbidden, under which condition.", user(c) + "\nWhich record is right?", [x[0] for x in N])
        b = max(range(len(N)), key=lambda i: p[i]); q = copy.deepcopy(N[b][1]); q["margin"] = round(p[0] - max(p[1:] or [0]), 3); ch += b > 0; O[c[0]] = [q, round(time.time() - t, 1), 0]
    try: X = json.load(open(sys.argv[4]))
    except Exception: X = {"model": sys.argv[1]}
    X[sys.argv[3] + "+contrast"] = O; json.dump(X, open(sys.argv[4], "w"), ensure_ascii=False, indent=0); m.close(); print(sys.argv[1][:20], sys.argv[3], "changed", ch, "of", len(O))
