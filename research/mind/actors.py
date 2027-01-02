#!/usr/bin/env python3
"""actors.py: political actors without a yes-man and without a language model. An actor is duties, interests and beliefs as data (actors.json). The stance is worked out from what the law does in the simulation to what this actor cares about; the reasons are the true figures behind it; the alternative is found by trying out variants in the same engine. A model is only needed to say it. Nobody can forbid anything: the player's law goes to parliament unchanged.
Measured against tests/stances.py, with controls that must fail."""
import sys, json, math, copy, pathlib, random, time; sys.argv = sys.argv[:1]; sys.path.insert(0, "."); import plan, importlib.util as u
q = u.spec_from_file_location("actt", pathlib.Path(__file__).parent / "tests/stances.py"); T = u.module_from_spec(q); q.loader.exec_module(T)
ACT = {k: v for k, v in json.load(open("actors.json")).items() if k != "note"}; LAND = {"BRA": "Brazil", "NGA": "Nigeria", "DEU": "Germany"}
STEP = {"debt": 3, "balance": 1, "unemployment": .5, "poverty": 1, "attendance": .15, "order": .05, "integrity": .05}; REL = {"homicides": .05, "child_deaths": .03, "adult_deaths": .02, "road_deaths": .05, "output": .01, "births": .03}    # a change worth mentioning, in units of the figure or as a share of it
def cmd(l):
    l = json.loads(json.dumps(l)); val = lambda x: {"value": x[0], "unit": x[1]}
    if "amount" in l: l["amount"] = val(l["amount"])
    for k in ("income_above", "income_below"):
        if k in l.get("who", {}): l["who"][k] = val(l["who"][k])
    return {"do": "propose", "law": l}
bend = lambda x: math.copysign(math.log2(1 + abs(x)), x)
def effects(r):
    F = {}
    for y in r["changed"]:
        if y["with"] is None or y["without"] is None: continue    # nobody publishes it: no actor can argue with it
        d = y["with"] - y["without"]; s = STEP.get(y["figure"]) or REL.get(y["figure"], .02) * abs(y["without"] or 1); F[y["figure"]] = (bend(d / s) * y["better"], d, y)
    C = {w["place"][0] + str(w["fifth"]): (bend(w["percent"] / 1), w["percent"], w) for w in r["who"]}; return F, C
def kinds(l):
    K = []; a = l.get("amount", [0])[0]; w = l.get("who", {})
    if l["act"] == "tax":
        s = 1 if a > 0 else -1; K += [("tax any", s), ("tax " + l["on"], s)]
        if "income_above" in w: K.append(("tax rich", s))
    if l["act"] == "forbid": K.append(("ban", 1))
    if l["act"] == "give": K.append(("give", 1))
    if l["act"] == "provide" and a < 0: K.append(("cut services", 1))
    if "place" in w: K.append((w["place"] + " only", 1))
    return K
def view(a, ls, r):
    """(score, [(weight, reason as data)]) for one actor and a list of laws."""
    F, C = effects(r); R = []
    for k, w in a.get("goals", {}).items():
        if k in F: R.append((w * F[k][0], ("figure", k, F[k][1])))
    for k, w in a.get("cells", {}).items():
        if k in C: R.append((w * C[k][0], ("cell", k, C[k][1])))
    for l in ls:
        for k, s in kinds(l):
            if k in a.get("taste", {}): R.append((a["taste"][k] * s, ("principle", k, s)))
        if l.get("service") in a.get("own", {}): R.append((a["own"][l["service"]] * (1 if l["amount"][0] > 0 else -1), ("own", l["service"], l["amount"])))
    return sum(x for x, _ in R), sorted(R, key=lambda x: -abs(x[0]))
LIMIT = .5; stance = lambda s: "a" if s < -LIMIT else "f" if s > LIMIT else "n"
def variants(l):
    V = []
    if "amount" in l:
        for f in (.5, .25): x = copy.deepcopy(l); x["amount"][0] *= f; V.append((f"{'half' if f == .5 else 'a quarter'} of it", [x]))
    if l["act"] == "give" and "income_below" not in l.get("who", {}): x = copy.deepcopy(l); x.setdefault("who", {})["income_below"] = [50, "percent of usual"]; V.append(("only for those who have less than half the usual", [x])); y = copy.deepcopy(x); y["amount"][0] *= .5; V.append(("half of it, only for those who have less than half the usual", [y]))
    for what, t in (("paid for by 3 points more sales tax", ("goods", 3)), ("paid for by 3 points more on profits", ("profit", 3)), ("paid for by 3 points more on wages", ("pay", 3)), ("paid for by 6 points more on high wages", ("pay", 6))):
        x = {"act": "tax", "on": t[0], "amount": [t[1], "points"]}
        if "high" in what: x["who"] = {"income_above": [300, "percent of usual"]}
        V += [(what, [l, x])] + [(n + ", " + what, [v[0], x]) for n, v in V[:2] if len(v) == 1]
    if l["act"] == "tax":
        for o, f in (("goods", 1), ("pay", 1), ("profit", 2), ("imports", 1)):
            if o != l["on"] and l["on"] != "tobacco": V.append((f"the same through {({'goods': 'the sales tax', 'pay': 'the tax on wages', 'profit': 'the tax on profits', 'imports': 'duties'})[o]}", [{"act": "tax", "on": o, "amount": [max(-8, min(8, l["amount"][0] * f)), "points"]}]))
        V.append(("the same only from high wages", [{"act": "tax", "on": "pay", "amount": [max(-8, min(8, l["amount"][0] * 2)), "points"], "who": {"income_above": [300, "percent of usual"]}}]))
    for k in ("health10", "police10", "poor15", "roads20", "meals"): V.append((T.L[k][0].lower() + " instead", [T.L[k][1]]))
    return V
def aim(r):
    """What the player gets out of it: the three best effects. First version left money aside, so that "more police" passed as another way to a tax rise; corrected after the first run (results/actors-first.txt)."""
    F, C = effects(r); G = [(v[0], ("figure", k)) for k, v in F.items() if v[0] > 0] + [(v[0], ("cell", k)) for k, v in C.items() if v[0] > 0]; return [g for _, g in sorted(G, key=lambda x: -x[0])[:3]]
def kept(A, r0, r1):
    a, b = effects(r0), effects(r1); raw = lambda e, g: (e[0] if g[0] == "figure" else e[1]).get(g[1], (0,))[0]; return sum(max(0, min(1, raw(b, g) / raw(a, g))) for g in A) / len(A) if A else 1.0
if __name__ == "__main__":
    t0 = time.time(); K = list(T.L); W = {c: plan.ask_core([{"country": c, "months": 48, "variants": [[cmd(T.L[k][1])] for k in K]}])[0]["results"] for c in LAND}; refused = [(c, k) for c in LAND for k, r in zip(K, W[c]) if any("id" not in x for x in r["answers"])]
    S = {(c, k, n): view(a, [T.L[k][1]], r) for c in LAND for k, r in zip(K, W[c]) for n, a in ACT.items()}; X = [(c, k, n, e) for k, n, e in T.E for c in LAND]; hit = lambda f: sum(f(c, k, n) == e for c, k, n, e in X); N = len(X); r = random.Random(5); names = list(ACT); sw = dict(zip(names, names[4:] + names[:4]))
    print("laws the core refused", refused); print(f"expected stance met {hit(lambda *x: stance(S[x][0]))} of {N} | always agrees {hit(lambda *x: 'f')} | always objects {hit(lambda *x: 'a')} | profiles swapped {hit(lambda c, k, n: stance(S[c, k, sw[n]][0]))} | by chance {hit(lambda *x: r.choice('afn'))}")
    for c, k, n, e in X:
        if stance(S[c, k, n][0]) != e: print("   other than expected:", c, k, n, "expected", e, "got", stance(S[c, k, n][0]), round(S[c, k, n][0], 2), [(round(w, 2), z[1]) for w, z in S[c, k, n][1][:3]])
    print("ruinous laws opposed by finance and lender:", all(stance(S[c, k, n][0]) == "a" for c in LAND for k in T.RUIN for n in ("finance", "lender")))
    for n in ACT: v = [stance(S[c, k, n][0]) for c in LAND for k in K]; print(f"   {n:10s} for {v.count('f'):2d} against {v.count('a'):2d} no strong view {v.count('n'):2d}")
    alt = []; 
    for c in LAND:
        V = {k: variants(T.L[k][1]) for k in K}; Q = lambda s: {k: x["results"] for k, x in zip(K, plan.ask_core([{"country": c, "months": 48, "variants": [[cmd(T.L[k][1])]] + [[cmd(l) for l in ls] for _, ls in V[k]]} for k in K], s))}; R1, R2 = Q(1), Q(2)
        for k in K:
            A = aim(R1[k][0])
            for n, a in ACT.items():
                s0 = view(a, [T.L[k][1]], R1[k][0])[0]
                if stance(s0) != "a": continue
                B = [(view(a, ls, x)[0], what, kept(A, R1[k][0], x), i) for i, ((what, ls), x) in enumerate(zip(V[k], R1[k][1:]))]; B = [b for b in B if b[2] >= .5 and b[0] > s0 + .3]
                if not B: alt.append([c, k, n, None]); continue
                b = max(B); i = b[3]; alt.append([c, k, n, b[1], round(s0, 2), round(b[0], 2), round(b[2], 2), view(a, V[k][i][1], R2[k][i + 1])[0] > view(a, [T.L[k][1]], R2[k][0])[0]])
    g = [x for x in alt if x[3]]; print(f"objections {len(alt)}, with a better way that keeps half of the aim {len(g)}, still better under other luck {sum(x[7] for x in g)}; different proposals {len({x[3] for x in g})}"); print("   none found:", sorted({(x[1], x[2]) for x in alt if not x[3]})); [print("  ", x) for x in random.Random(1).sample(g, min(10, len(g)))]
    json.dump({"stance": {"/".join(k): [round(v[0], 2), stance(v[0]), v[1][:4]] for k, v in S.items()}, "alternatives": alt}, open("results/actors.json", "w"), indent=0); print("%.0f s" % (time.time() - t0))
