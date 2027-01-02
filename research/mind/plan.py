#!/usr/bin/env python3
"""plan.py MODEL OUT.json: who should choose what a minister or a rival state does: search in the real engine, or the model? (new core of claude/simulation-core, tryout, four years; the sizes of that core are its own business, here only the choosing is measured)
For a goal in a country: 8 laws from the core's own table. Score = gain of the chosen law / gain of the best one; laws that raise debt by more than 2 points of output count as failed (that limit is told to all).
random | blind: the model sees only the laws | sighted: the model sees what the engine says each law does | search: the engine takes the best. Bars, before the run: the model is useful as a chooser if sighted >= 0.9; worth asking without the engine if blind >= 0.7."""
import sys, random, subprocess as sp; from lib import *
S = W; G = S / "bin/Godot_v4.8-stable_linux.x86_64"
def law(act, v, unit, **k): return {"do": "propose", "law": {"act": act, "amount": {"value": v, "unit": unit}, **k}}
L = [("10% more money for hospitals and clinics", law("provide", 10, "percent", service="health")), ("10% more money for schools", law("provide", 10, "percent", service="schools")), ("10% more money for police and courts", law("provide", 10, "percent", service="safety")), ("10% more money for roads", law("provide", 10, "percent", service="roads")),
     ("a free meal a day for every pupil", law("provide", 1, "meals a day", service="meals", who={"pupils": True})), ("20 dollars a month for everyone over 65", law("give", 20, "dollars a month", who={"age": [66, 120]})), ("10 dollars a month for everyone who lives on less than 3 dollars a day", law("give", 10, "dollars a month", who={"income_below": {"value": 3, "unit": "dollars a day"}})),
     ("cigarettes 50% dearer", law("tax", 50, "percent of price", on="tobacco")), ("a ban on smoking with 500 inspectors", {"do": "propose", "law": {"act": "forbid", "what": "smoking", "inspectors": 500}}), ("a ban on child work with 500 inspectors", {"do": "propose", "law": {"act": "forbid", "what": "child work", "inspectors": 500}}),
     ("taxes on pay 3 points lower", law("tax", -3, "points", on="pay")), ("sales tax 2 points lower", law("tax", -2, "points", on="goods")), ("10% less money for police and courts", law("provide", -10, "percent", service="safety"))]
GOAL = [("child_deaths", -1, "fewer children who die before five"), ("adult_deaths", -1, "fewer adults who die before sixty"), ("attendance", 1, "children spend more years at school"), ("homicides", -1, "fewer murders"), ("poverty", -1, "fewer people in extreme poverty"), ("unemployment", -1, "fewer people without work")]
LAND = {"NGA": "Nigeria", "IND": "India", "BRA": "Brazil", "ZAF": "South Africa", "ETH": "Ethiopia"}
def ask_core(Q, seed=1):
    json.dump(Q, open(S / "q.json", "w")); sp.run([str(G), "--headless", "--path", str(S / "coreproj"), "-s", str(pathlib.Path(__file__).parent / "core_try.gd"), "--", str(S / "q.json"), str(S / "a.json"), str(seed)], capture_output=True, timeout=300); return json.load(open(S / "a.json"))
if __name__ == "__main__":
    A = ask_core([{"country": c, "months": 48, "variants": [[l] for _, l in L]} for c in LAND]); r = random.Random(4); R = []; m = Mind(sys.argv[1]) if sys.argv[1] != "none" else None
    bad = [x["answers"] for a in A for x in a["results"] if any(y.get("unknown") or y.get("missing") for y in x["answers"])]; print("tryout ms per law", round(sum(a["ms"] for a in A) / len(A) / len(L), 1), "laws refused", len(bad), flush=True)
    for (c, name), a in zip(LAND.items(), A):
        D = [{y["figure"]: y for y in x["changed"]} for x in a["results"]]; eff = lambda i, f: D[i][f]["with"] - D[i][f]["without"] if f in D[i] else 0.0
        for f, sg, say in GOAL:
            gain = lambda i: 0.0 if eff(i, "debt") > 2 else sg * eff(i, f)
            best = max(range(len(L)), key=gain)
            if gain(best) <= 1e-6: continue
            o = r.sample([i for i in range(len(L)) if i != best], 7) + [best]; r.shuffle(o); row = {"goal": [c, f], "best": L[best][0], "random": sum(max(0, gain(i)) for i in o) / 8 / gain(best)}
            if m:
                SY = "You advise a minister. Choose the law that reaches the goal best within four years. Debt may not rise by more than 2 points of output."; u = f"Country: {name}\nGoal: {say}\nWhich law?"
                b = m.pick(SY, u, [L[i][0] for i in o], turns=2); row["blind"] = max(0, gain(o[b.index(max(b))])) / gain(best)
                txt = [f"{L[i][0]} -> {say.split(' who')[0].split(' in ')[0].split(' without')[0]}: {abs(100 * eff(i, f) / (abs(D[i][f]['without']) or 1)) if f in D[i] else 0:.1f}% {'better' if sg * eff(i, f) > 0 else 'worse' if sg * eff(i, f) < 0 else 'no change'}; debt {eff(i, 'debt'):+.1f} points" for i in o]
                b = m.pick(SY, u.replace("Which law?", "The ministry has worked out what each law does. Which law?"), txt, turns=2); row["sighted"] = max(0, gain(o[b.index(max(b))])) / gain(best)
            R.append(row)
    k = [x for x in ("random", "blind", "sighted") if x in R[0]]; print(sys.argv[1][:24], "goals", len(R), {x: round(sum(q[x] for q in R) / len(R), 2) for x in k}, "| search 1.00 | best laws used", len({q["best"] for q in R}), flush=True)
    json.dump(R, open(sys.argv[2], "w"), indent=0); m and m.close()
