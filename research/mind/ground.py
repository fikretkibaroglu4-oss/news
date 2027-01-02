#!/usr/bin/env python3
"""ground.py MODEL OUT.json dev|final MODE...: from words to laws the new core can carry out. The list of acts is read from the core's own file, so the grammar allows nothing that the core does not know.
one      message -> laws in one go, held to the grammar
fields   as `one`; then the engine asks for every argument the chosen act could have whether the message says anything about it (a question with two answers, place averaged), and has the law written again with exactly those fields: none that was not said, none that was forgotten
steps    first said in plain clauses (read.py, `new`), then each clause -> one law: act, then only the arguments of that act (a grammar for each act)
Scored by program against tests/ground.py."""
import sys; from lib import *; import importlib.util as u, subprocess as sp; import read
q = u.spec_from_file_location("gt", pathlib.Path(__file__).parent / "tests/ground.py"); T = u.module_from_spec(q); q.loader.exec_module(T)
A = json.loads(sp.run(["git", "show", "origin/claude/simulation-core:game/core/data/acts.json"], capture_output=True, text=True).stdout)
N = {"type": "number"}; I = {"type": "integer"}
def obj(req, **k): return {"type": "object", "properties": k, "required": req, "additionalProperties": False}
WHO = {"age": obj(["from", "to"], **{"from": I, "to": I}), "place": {"enum": ["town", "country"]}, **{k: obj(["value", "unit"], value=N, unit={"enum": A["who"][k]["units"]}) for k in ("income_below", "income_above")}, "pupils": {"const": True}}
def act(name, a):
    g = {"act": {"const": name}}; need = ["act"]
    for k, v in a["arguments"].items():
        if v["type"] == "one of": g[k] = {"enum": v["values"]}
    if a.get("who"): ks = list(WHO) if a["who"] is True else a["who"]; g["who"] = obj([], **{k: WHO[k] for k in ks})
    for k, v in a["arguments"].items():
        if v["type"] == "amount": g["amount"] = N; g["unit"] = {"enum": v["units"]}; need += ["amount", "unit"]
        elif v["type"] == "number": g[k] = N
        elif v.get("needed"): need.append(k)
    g["only_if"] = {"type": "array", "maxItems": 2, "items": obj(["figure", "is", "value"], figure={"enum": A["figures"]}, **{"is": {"enum": ["above", "below"]}, "value": N})}
    g["from"] = I; g["until"] = I; return obj(need, **g)
NO = obj(["act", "missing"], act={"const": "not possible here"}, missing={"type": "string"})
LAW = {"anyOf": [act(k, v) for k, v in A["acts"].items()] + [NO]}; ALL = obj(["laws"], laws={"type": "array", "minItems": 1, "maxItems": 3, "items": LAW})
def sheet():
    L = ["who (all that apply, leave out if everybody): age from-to in years; place: town or country; income_below / income_above: what people live on; pupils: only those at school."]
    for k, v in A["acts"].items():
        L.append(f"{k}: {v['says']}. " + " ".join(f"{a}: {'/'.join(x.get('values', x.get('units', [])))}{' (' + x['says'] + ')' if x.get('says') else ''}." for a, x in v["arguments"].items()))
    return "\n".join(L + ["from, until: months from now, if said. only_if: conditions on a figure of the country (" + ", ".join(A["figures"]) + "), if said.", "not possible here: nothing in this list does what was decided; name what is missing."])
SY = "You turn decisions of a head of government into laws the state can carry out, as JSON, using only this list. A negative amount lowers or cuts. Fill in only what was said.\n" + sheet()
SHOT = [("Decision: Women and men under 30 in the countryside get 25 dollars a month for a year", '{"laws": [{"act": "give", "who": {"age": {"from": 0, "to": 29}, "place": "country"}, "amount": 25, "unit": "dollars a month", "until": 12}]}'), ("Decision: Paint all trains green.", '{"laws": [{"act": "not possible here", "missing": "painting trains"}]}')]
ASK = {"age": "an age of the people it is for", "place": "that it is only for towns or only for the countryside", "income_below": "that it is only for people who have less than a certain income", "income_above": "that it is only for people who have more than a certain income", "pupils": "that it is for children at school",
       "from": "a time when it starts later than now", "until": "how long it lasts or when it ends", "only_if": "a condition of the whole country under which it applies (such as debt, prices or unemployment)", "inspectors": "how many people check it"}
def said(m, t, law, k):
    what = law["act"] + " " + str(law.get("service") or law.get("on") or law.get("what") or "money")
    p = m.pick("You check what a decision says. Go only by its words.", f"Decision: {t}\nIt is about the part: {what}.\nDoes the decision say {ASK[k]}?", ["yes, it says so", "no, it says nothing about that"]); return p[0]
def exact(m, t, law):
    a = A["acts"][law["act"]]; g = act(law["act"], a); P = g["properties"]; sure = {}
    for k in [k for k in ("inspectors", "from", "until", "only_if") if k in P] + (list(P["who"]["properties"]) if "who" in P else []): sure[k] = round(said(m, t, law, k), 2)
    have = [k for k, v in sure.items() if v > .5]; w = [k for k in have if k in WHO]; fix = {k: {"const": law[k]} for k in ("service", "on", "what") if k in law}
    q = {k: fix.get(k, v) for k, v in P.items() if k in ("act", "service", "on", "what", "amount", "unit") or k in have}
    if w: q["who"] = obj(w, **{k: WHO[k] for k in w})
    if "only_if" in q: q["only_if"] = {**q["only_if"], "minItems": 1}
    need = [k for k in q if k in ("act", "service", "on", "what", "amount", "unit")] + [k for k in q if k in have] + (["who"] if w else [])
    return js(m.chat(SY, "Decision: " + t, 200, SHOT, obj(["laws"], laws={"type": "array", "minItems": 1, "maxItems": 1, "items": obj(need, **q)})))["laws"], sure
def norm(ls):
    R = []
    for l in ls or []:
        if l["act"] == "not possible here": continue
        l = dict(l); w = dict(l.get("who") or {})
        if isinstance(w.get("age"), dict): w["age"] = [w["age"]["from"], min(120, w["age"]["to"])]
        if "age" in w: w["age"] = [w["age"][0], 120 if w["age"][1] >= 99 else w["age"][1]]
        for k in ("income_below", "income_above"):
            if isinstance(w.get(k), dict): w[k] = [w[k]["value"], w[k]["unit"]]
        if w: l["who"] = w
        else: l.pop("who", None)
        if l.get("only_if"): l["only_if"] = [[c["figure"], c["is"], c["value"]] if isinstance(c, dict) else c for c in l["only_if"]]
        else: l.pop("only_if", None)
        for k in ("from", "until"):
            if not l.get(k): l.pop(k, None)
        if isinstance(l.get("amount"), (int, float)): l["amount"] = round(l["amount"])
        R.append(json.dumps(l, sort_keys=True))
    return sorted(R)
def to_core(l):
    """The same law in the words of the core (amount and incomes as {value, unit}, conditions as records)."""
    l = json.loads(json.dumps(l)); w = l.get("who", {})
    if "amount" in l: l["amount"] = {"value": l["amount"], "unit": l.pop("unit")}
    if isinstance(w.get("age"), dict): w["age"] = [w["age"]["from"], w["age"]["to"]]
    for k in ("income_below", "income_above"):
        if isinstance(w.get(k), list): w[k] = {"value": w[k][0], "unit": w[k][1]}
    l["only_if"] = [dict(zip(("figure", "is", "value"), c)) if isinstance(c, list) else c for c in l.get("only_if", [])] or l.pop("only_if", None)
    return {"do": "propose", "law": {k: v for k, v in l.items() if v is not None}}
if __name__ == "__main__":
    m = Mind(sys.argv[1], ctx=6144); out = sys.argv[2]; cases = T.DEV if sys.argv[3] == "dev" else T.C; O = json.load(open(out)) if pathlib.Path(out).exists() else {"model": sys.argv[1]}
    for mode in sys.argv[4:]:
        R = []; t0 = time.time()
        for t, gold in cases:
            s = time.time(); p = ""
            if mode == "steps":
                p = read.read(m, ("x", "law", "", t), "new"); L = []
                for c in (p or {}).get("clauses", []): x = js(m.chat(SY, "Decision: " + read.back({"clauses": [c]}), 200, SHOT, obj(["laws"], laws={"type": "array", "minItems": 1, "maxItems": 1, "items": LAW}))); L += (x or {}).get("laws", [])
            else:
                x = js(m.chat(SY, "Decision: " + t, 260, SHOT, ALL, think=int(mode[5:]) if mode.startswith("think") else 0)); L = (x or {}).get("laws", [])
                if mode == "fields":
                    p = {"first": L, "sure": []}; M = []
                    for l in L:
                        if l["act"] == "not possible here": M.append(l); continue
                        y, sure = exact(m, t, l); M += y; p["sure"].append(sure)
                    L = M
            R.append([t, L, norm(L) == norm(gold), round(time.time() - s, 1), p])
        O[sys.argv[3] + "/" + mode] = R; json.dump(O, open(out, "w"), ensure_ascii=False, indent=0); print(sys.argv[1][:26], "ground", sys.argv[3], mode, sum(r[2] for r in R), "of", len(R), "%.0f s" % (time.time() - t0), flush=True)
    m.close()
