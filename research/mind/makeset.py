#!/usr/bin/env python3
"""makeset.py OUT.json [N]: messages whose wording does not come from me. A program draws laws from the core's own table (fixed seed), a much larger model (Qwen3.5 9B, control only) says each one as a given person would. Reason: I wrote tests/ground.py AND the reader, so that set flatters the reader.
Each message is then read by hand, before any reader has seen it, and dropped only if it does not say what the law says (list in the file, with the reason). Scored like tests/ground.py."""
import sys, random; from lib import *
R = random.Random(2027); n = int(sys.argv[2]) if len(sys.argv) > 2 else 48
WHO = [("someone typing in a hurry on a phone, lower case, a typo or two, no full stop", 3), ("an old general, short orders", 2), ("a chatty mayor who explains why first", 3), ("a young activist, informal", 2), ("a dry civil servant", 1), ("a farmer's daughter in simple words", 2), ("someone ironic", 1)]
def law():
    k = R.choice(["give", "give", "give", "tax", "tax", "tax", "provide", "provide", "provide", "forbid"]); l = {"act": k}; say = []
    def who(ks):
        w = {}; x = R.choice(ks)
        if x in ("age", "both"): a = R.choice([(66, 120), (0, 4), (18, 25), (0, 17), (55, 120), (16, 20), (75, 120)]); w["age"] = list(a); say.append(f"only people aged {a[0]} to {a[1]}" if a[1] < 120 else f"only people aged {a[0]} and older")
        if x in ("place", "both"): w["place"] = R.choice(["town", "country"]); say.append({"town": "only in towns and cities", "country": "only in the countryside, villages"}[w["place"]])
        if x == "below": v = R.choice([2, 3, 4, 5]); w["income_below"] = [v, "dollars a day"]; say.append(f"only people who live on less than {v} dollars a day")
        if x == "above": v = R.choice([200, 300, 500]); w["income_above"] = [v, "percent of usual"]; say.append(f"only people who earn more than {v // 100} times the usual income")
        if w: l["who"] = w
    if k == "give": v = R.choice([8, 12, 25, 35, 60, 90, 150]); l.update(amount=v, unit="dollars a month"); say.append(f"the state gives money to people: {v} dollars a month each"); who(["age", "age", "place", "both", "below"])
    if k == "tax":
        o = R.choice(["pay", "profit", "goods", "imports", "tobacco"]); v = R.choice([1, 2, 3, 4, 5, 6]) * R.choice([1, 1, -1]); l["on"] = o
        if o == "tobacco": v = R.choice([10, 25, 40, 70]); l.update(amount=v, unit="percent of price"); say.append(f"cigarettes and tobacco get {v} percent dearer through tax")
        else: l.update(amount=v, unit="points"); say.append({"pay": "tax on wages", "profit": "tax on company profits", "goods": "sales tax", "imports": "customs duty on imports"}[o] + f" goes {'up' if v > 0 else 'down'} by {abs(v)} percentage points")
        if o == "pay": who(["none", "above", "none"])
    if k == "provide":
        s = R.choice(["health", "schools", "safety", "roads", "meals"]); l["service"] = s; T = {"health": "health care (hospitals, doctors)", "schools": "schools", "safety": "police and courts", "roads": "roads"}
        if s == "meals": v = R.choice([1, 2]); l.update(amount=v, unit="meals a day", who={"pupils": True}); say.append(f"every pupil gets {v} free meal{'s' if v > 1 else ''} a day at school")
        elif R.random() < .5: v = R.choice([5, 10, 15, 20, 30]) * R.choice([1, 1, -1]); l.update(amount=v, unit="percent"); say.append(f"spending on {T[s]} goes {'up' if v > 0 else 'down'} by {abs(v)} percent")
        elif s in ("health", "schools", "safety"): v = R.choice([500, 2000, 8000, 30000]); l.update(amount=v, unit="places"); say.append({"health": f"room and staff for {v} more patients", "schools": f"{v} more school places", "safety": f"{v} more police posts"}[s]); who(["none", "place"])
        else: v = R.choice([20, 50, 400]) * 1000000; l.update(amount=v, unit="dollars a year"); say.append(f"{v // 1000000} million dollars more a year for {T[s]}")
    if k == "forbid":
        l["what"] = R.choice(["smoking", "child work"]); say.append({"smoking": "smoking is forbidden for everybody", "child work": "children may no longer work"}[l["what"]])
        if R.random() < .6: v = R.choice([100, 300, 1500]); l["inspectors"] = v; say.append(f"{v} inspectors check it")
    x = R.random()
    if x < .22: v = R.choice([1, 2, 3, 4]); l["until"] = 12 * v; say.append(f"it lasts {v} year{'s' if v > 1 else ''}")
    elif x < .4: v = R.choice([3, 6, 24]); l["from"] = v; say.append({3: "it starts in three months", 6: "it starts in six months", 24: "it starts in two years"}[v])
    elif x < .58: f, i, v, t = R.choice([("debt", "below", 60, "only while government debt is below 60 percent"), ("unemployment", "above", 9, "only while unemployment is above 9 percent"), ("inflation", "above", 10, "only while inflation is above 10 percent")]); l["only_if"] = [[f, i, v]]; say.append(t)
    return l, say
if __name__ == "__main__":
    m = Mind("Qwen3.5-9B-Q4_K_M.gguf"); out = []; W = [w for w, k in WHO for _ in range(k)]
    for i in range(n):
        ls = [law()]; 
        if i % 6 == 5: ls.append(law())
        facts = [s for _, say in ls for s in say]; w = R.choice(W)
        t = m.chat("You write test messages for a game in which the player is head of government and decides in free words. You get the facts of a decision and a person. Write the message that this person would type: one or two sentences, natural, no list, no quotation marks. Every fact must be in it, with the exact numbers, and nothing that changes it. Do not use the wording of the facts; say it the way people talk.", f"Person: {w}\nFacts:\n- " + "\n- ".join(facts), 120, temp=.9, seed=i).strip().strip('"')
        out.append({"text": t, "laws": [l for l, _ in ls], "facts": facts, "person": w}); json.dump(out, open(sys.argv[1], "w"), ensure_ascii=False, indent=0)
    m.close(); print("made", len(out))
