#!/usr/bin/env python3
"""ground.py MODEL OUT.json dev|final MODE...: from words to laws the new core can carry out. The list of acts is read from the core's own file, so the grammar allows nothing that the core does not know.
one      message -> laws in one go, held to the grammar
fields   as `one`; then the engine asks for every argument the chosen act could have whether the message says anything about it (a question with two answers, place averaged), and has the law written again with exactly those fields: none that was not said, none that was forgotten
steps    first said in plain clauses (read.py, `new`), then each clause -> one law: act, then only the arguments of that act (a grammar for each act)
ask      no form at all until the end: the message is split into single measures in words; the model points at the kind of act in a plain list; the engine asks for each argument whether it is said; only then is a tiny record written, whose numbers can only be numbers of the message (also as words, doubled to a minus, years turned into months, "over 65" as 66). So no number can come from the model
roles    nothing is written by the model except the split into single measures. The engine finds every number in the message by rule and asks what it stands for (size of the change, an age, how long, when it starts, who checks, an income, the state of the country); then only what is still open: up or down, older or younger, town or countryside, in what it is measured. The law is put together by the engine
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
WN = {"one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "fifteen": 15, "twenty": 20, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90, "a": 1, "an": 1}; MUL = {"hundred": 1e2, "thousand": 1e3, "million": 1e6, "billion": 1e9}
def numbers(t):
    """Every number the message holds, as figures, by rule."""
    t = re.sub(r"(?<=\d)[.,](?=\d{3}\b)", "", t.lower()); R = []; W = re.findall(r"\d+(?:\.\d+)?|[a-z]+", t); i = 0
    while i < len(W):
        v = float(W[i]) if W[i][0].isdigit() else WN.get(W[i]); j = i + 1
        if v is not None:
            if v in (20, 30, 40, 50, 60, 70, 80, 90) and j < len(W) and 0 < WN.get(W[j], 0) < 10 and W[j] not in ("a", "an"): v += WN[W[j]]; j += 1
            k = j
            while k < len(W) and W[k] in MUL: v *= MUL[W[k]]; k += 1
            if W[i] not in ("a", "an") or k > j: R.append(v)
            j = k
        i = j
    for w, v in (("third", 33), ("half", 50), ("halve", 50), ("quarter", 25), ("fifth", 20), ("tenth", 10), ("double", 100), ("triple", 200)):
        if re.search(rf"\b{w}", t): R.append(v)
    for w, v in (("once", 1), ("twice", 2), ("half a year", 6), ("a year", 12)):
        if re.search(rf"\b({w})\b", t): R.append(v)
    return sorted({int(x) if x == int(x) else x for x in R})
KIND = [("money paid to people", dict(act="give")), ("the tax on wages and other pay", dict(act="tax", on="pay")), ("the tax on the profits of firms", dict(act="tax", on="profit")), ("the sales tax on goods people buy", dict(act="tax", on="goods")), ("the duty on goods from abroad", dict(act="tax", on="imports")), ("the price of or tax on cigarettes and tobacco", dict(act="tax", on="tobacco")),
        ("more or less health care: hospitals, doctors, nurses", dict(act="provide", service="health")), ("more or less schooling: schools, teachers, school places", dict(act="provide", service="schools")), ("more or less police and courts", dict(act="provide", service="safety")), ("more or less spending on roads", dict(act="provide", service="roads")), ("meals for people or pupils", dict(act="provide", service="meals")), ("a ban on smoking", dict(act="forbid", what="smoking")), ("a ban on child work", dict(act="forbid", what="child work")), ("something else, none of these", None)]
ASK2 = {**ASK, "only_if": "a condition about the state of the whole country, such as 'if inflation is above ...', 'as long as unemployment ...', 'once debt ...'", "from": "that it starts later than now, such as 'from next spring' or 'in two years'", "until": "for how long it applies or when it ends, such as 'for two years' or 'until 2040'"}
UNIT = {"places": "a number of people, posts, beds or places", "dollars a year": "a sum of money a year", "percent": "a percent or a part of what there is now", "meals a day": "meals a day", "dollars a month": "a sum of money a month for each person", "percent of pay": "a percent of a normal wage"}
SPLIT = "Write down the separate measures of a decision, one on each line, each as a full short sentence in English. Keep every number, person, place, time and condition. Most decisions have only one measure. When it starts, how long it lasts, under which condition, and who checks or enforces it belong to the measure and get no line of their own. Do not add anything."
def ask(m, t):
    p = m.chat(SPLIT, "Decision: " + t, 160, [("Decision: Fishermen over 50 get a new net from us, and no more ships from abroad within 12 miles", "Fishermen over 50 get a new net from the state.\nShips from abroad may not come within 12 miles."), ("Decision: as long as it doesnt rain, farmers in the north get water for free", "As long as it does not rain, farmers in the north get water for free.")])
    L = []; log = []; C = numbers(t)
    cs = [x.strip("-*• ") for x in p.split("\n") if x.strip()][:3]
    for c in cs:
        whole = t if len(cs) == 1 else c
        q = m.pick("You sort decisions of a government by what they change directly.", f"Decision: {c}\nWhat does it change directly?", [k for k, _ in KIND], turns=3); b = max(range(len(KIND)), key=lambda i: q[i]); log.append([c, KIND[b][0], round(q[b], 2)])
        if KIND[b][1] is None: L.append({"act": "not possible here", "missing": c}); continue
        k0 = KIND[b][1]; a = A["acts"][k0["act"]]; P = act(k0["act"], a)["properties"]; sure = {}
        for k in [k for k in ("inspectors", "from", "until", "only_if") if k in P] + (list(P["who"]["properties"]) if "who" in P else []):
            if not C and k not in ("place", "pupils"): continue    # an age, a time, an income or a condition needs a number; without one in the message nothing could be written down
            sure[k] = round(m.pick("You check what a decision says. Go only by its words.", f"Decision: {whole}\nDoes the decision say {ASK2[k]}?", ["yes, it says so", "no, it says nothing about that"])[0], 2)
        have = [k for k, v in sure.items() if v > .5]; log[-1].append(sure)
        e = lambda *x: {"enum": sorted({y for z in x for y in z})}; pos = [int(x) for x in C if x == int(x)]; yr = [12 * x for x in pos if x <= 20]
        q = {k: {"const": v} for k, v in k0.items()}
        for k in ("amount", "unit"):
            if k in P: q[k] = e(C, [-x for x in C], [1] if k0.get("service") == "meals" else []) if k == "amount" else P[k]
        if "unit" in q and len(P["unit"]["enum"]) > 1 and k0["act"] != "tax":
            us = [x for x in P["unit"]["enum"] if (x == "meals a day") == (k0.get("service") == "meals")]; z = m.pick("You check what a decision says. Go only by its words.", f"Decision: {c}\nIn what is it measured?", [UNIT[x] for x in us]) if len(us) > 1 else [1]; q["unit"] = {"const": us[max(range(len(us)), key=lambda i: z[i])]}
        if "amount" in q and k0["act"] == "tax": q["unit"] = {"const": "percent of price"} if k0["on"] == "tobacco" else {"const": "points"}
        if "amount" in q and not q["amount"]["enum"]: L.append({**k0, "missing": "amount"}); continue
        if "inspectors" in have: q["inspectors"] = e(pos)
        for k in ("from", "until"):
            if k in have: q[k] = e(pos, yr)
        w = {}; low = t.lower(); ov = [x for x in pos if re.search(rf"\b(over|above|older than|more than|über)\s+{x}\b", low)]; un = [x for x in pos if re.search(rf"\b(under|below|younger than|less than|unter)\s+{x}\b", low)]    # the words "over 65" leave 65 out: a rule of the language, not a guess
        for k in have:
            if k == "age": w[k] = obj(["from", "to"], **{"from": e([x for x in pos if x not in ov], [x + 1 for x in ov], [0]), "to": e([x for x in pos if x not in un], [x - 1 for x in un if x], [120])})
            elif k in ("income_below", "income_above"): w[k] = obj(["value", "unit"], value=e(C, [100 * x for x in C if x < 10]), unit=WHO[k]["properties"]["unit"])
            elif k in WHO: w[k] = WHO[k]
        if w: q["who"] = obj(list(w), **w)
        if "only_if" in have: q["only_if"] = {"type": "array", "minItems": 1, "maxItems": 1, "items": obj(["figure", "is", "value"], figure={"enum": A["figures"]}, **{"is": {"enum": ["above", "below"]}, "value": e(C)})}
        r = js(m.chat("You copy the numbers of a decision into a record. amount: how much is given, added or, with a minus, taken away. Times are in months from now. 'over 65' starts at 66, 'from 65' starts at 65; an open end is 120. Incomes: 'three times the usual' is 300 percent of usual.", "Decision: " + whole, 160, (), obj(list(q), **q)))
        if r: L.append(r)
    return L, log
FRAC = {"third": 33, "half": 50, "halve": 50, "halves": 50, "halved": 50, "quarter": 25, "fifth": 20, "tenth": 10, "double": 100, "doubled": 100, "twice": 2, "once": 1}; TIME = {"year": 12, "years": 12, "month": 1, "months": 1, "week": .25, "weeks": .25, "yr": 12, "yrs": 12, "jahr": 12, "jahre": 12, "jahren": 12, "monat": 1, "monate": 1}
def spans(t):
    """[(value, in months if a length of time follows, the words around it)] for every number in the message."""
    t = re.sub(r"(?<=\d)[.,](?=\d{3}\b)", "", t); W = re.findall(r"\d+(?:\.\d+)?|[^\W\d]+(?:'[a-z]+)?|[^\w\s]", t); L = [w.lower() for w in W]; R = []; i = 0
    while i < len(W):
        v = None; j = i + 1; w = L[i]; nx = L[j] if j < len(L) else ""
        if w[0].isdigit(): v = float(w)
        elif w in ("a", "an", "one", "next", "half") and (nx in ("year", "month") or (w == "half" and L[j:j + 2] in (["a", "year"], ["a", "dozen"]))):
            if w == "half": R.append([6, 6, i, i + 3]); i += 3; continue
            if w == "next" or i and L[i - 1] in ("for", "in", "after", "within", "than", "about", "of", "lasts", "until"): R.append([1, TIME[nx], i, j + 1])    # "40 dollars a month" is a rate, not a length of time
            i = j + 1; continue
        elif w in ("a", "an") and nx in MUL: v = 1.0
        elif w in WN and w not in ("a", "an"): v = float(WN[w])
        elif w in FRAC: v = float(FRAC[w])
        if v is None: i += 1; continue
        if v in (20, 30, 40, 50, 60, 70, 80, 90) and L[i] in WN:
            if nx == "-": nx = L[j + 1] if j + 1 < len(L) else ""; j += nx in WN
            if 0 < WN.get(nx, 0) < 10: v += WN[nx]; j += 1
        while j < len(L) and (L[j] in MUL or L[j] in ("k", "mio", "m") and L[i][0].isdigit()): v *= {**MUL, "k": 1e3, "mio": 1e6, "m": 1e6}[L[j]]; j += 1
        mo = next((v * TIME[x] for n, x in enumerate(L[j:j + 2]) if x in TIME and not (n and L[j] in ("a", "per", "each", "every", "pro", "dollars", "percent", "%"))), None) if "old" not in L[j:j + 3] else None
        R.append([v, mo, i, j]); i = j
    f = lambda x: int(x) if x == int(x) else x
    return [(f(v), f(mo) if mo else None, " ".join(W[max(0, a - 4):a]) + " [" + " ".join(W[a:b]) + "] " + " ".join(W[b:b + 5])) for v, mo, a, b in R]
ROLE = {"amount": "the size of the change: how much or how many, more or less", "age": "an age of people", "until": "how long it goes on, until it ends", "from": "how long from now until it starts", "inspectors": "how many people check or enforce it", "income_below": "an income: it is for people who have less than that", "income_above": "an income: it is for people who have more than that", "only_if": "a level of debt, prices or unemployment in the country, as a condition", "x": "something else"}
FIG = {"output": "output", "debt": "government debt", "balance": "the budget balance", "unemployment": "unemployment", "poverty": "poverty", "inflation": "inflation or prices", "population": "population"}
SIZE = {"give": "how much money each of them gets", "tax": "by how much the tax or price changes", "meals": "how many meals"}
KIND2 = KIND[:-1] + [("nothing by itself: it only says when, how long, under which condition, for whom or who checks it", "part"), KIND[-1]]
def roles(m, t):
    G = "You check what a decision says. Go only by its words."; ask1 = lambda q, o, turns=None: (lambda p: max(range(len(o)), key=lambda i: p[i]))(m.pick(G, q, o, turns)); best = lambda q, D, turns=None: list(D)[ask1(q, list(D.values()), turns)]
    p = m.chat(SPLIT, "Decision: " + t, 160, [("Decision: Fishermen over 50 get a new net from us, and no more ships from abroad within 12 miles", "Fishermen over 50 get a new net from the state.\nShips from abroad may not come within 12 miles."), ("Decision: as long as it doesnt rain, farmers in the north get water for free", "As long as it does not rain, farmers in the north get water for free.")])
    cs = [x.strip("-*• ") for x in p.split("\n") if x.strip()][:4]; ks = []; log = []; L = []
    for c in cs:
        KK = KIND2 if ks else KIND    # the first line cannot be a mere addition
        q = m.pick("You sort decisions of a government by what they change directly.", f"Decision: {c}\nWhat does it change directly?", [k for k, _ in KK], turns=3); b = max(range(len(KK)), key=lambda i: q[i]); k = KK[b][1]; log.append([c, KK[b][0], round(q[b], 2)])
        if k == "part": ks[-1] = (ks[-1][0] + " " + c, ks[-1][1]); continue
        if k not in [x[1] for x in ks] or k is None: ks.append((c, k))
    if not ks: return [{"act": "not possible here", "missing": t}], log
    one = len([1 for _, k in ks if k]) == 1; S0 = spans(t); got = {i: {} for i in range(len(ks))}
    if len(ks) > 1 and one: ks = [x for x in ks if x[1]] + [x for x in ks if not x[1]]
    for i, (c, k) in enumerate(ks):
        if k is None: L.append({"act": "not possible here", "missing": c}); continue
        whole = t if one else c; N = S0 if one else spans(c); a = A["acts"][k["act"]]; P = act(k["act"], a)["properties"]; can = set(P) | (set(P["who"]["properties"]) if "who" in P else set()); l = dict(k); w = {}; r = {}
        for v, mo, sn in N:
            o = {x: y for x, y in ROLE.items() if x in can or x == "x"}
            if "amount" in o: o["amount"] = SIZE.get(k.get("service") or k["act"], o["amount"])
            if mo is None: o.pop("until", 0); o.pop("from", 0)
            else: o = {x: y for x, y in o.items() if x in ("until", "from", "x", "amount")}
            x = best(f"Decision: {whole}\nWhat does the number in brackets stand for: \"{sn.strip()}\"?", o, min(4, len(o))); r.setdefault(x, []).append((v, mo, sn)); log[-1].append([sn, x])
        if "amount" in P and not r.get("amount") and len(r.get("x", [])) == 1: r["amount"] = r.pop("x")    # the law needs a size and one number is left
        if "amount" in P and not r.get("amount") and len(N) > 1:    # a law of this kind needs a size: ask for it directly
            i2 = ask1(f"Decision: {whole}\nWhich part says {SIZE.get(k.get('service') or k['act'], 'how much or how many more or less')}?", [x[2].strip() for x in N] + ["none of these"], min(4, len(N) + 1))
            if i2 < len(N):
                for x in r: r[x] = [y for y in r[x] if y != N[i2]]
                r["amount"] = [N[i2]]
        if "amount" in P:
            v = r.get("amount", [[None]])[0][0]; us = P["unit"]["enum"]
            if v is None and k.get("service") == "meals": v = 1
            if v is None: l["missing"] = "amount"; L.append(l); continue
            if k["act"] != "give" and k.get("service") != "meals" and best(f"Decision: {whole}\nWhat happens to {'the price of tobacco' if k.get('on') == 'tobacco' else 'this tax' if k['act'] == 'tax' else 'this service'}?", {"u": "it goes up, there will be more of it", "d": "it goes down, there will be less of it"}) == "d": v = -v
            if k["act"] == "tax": u = "percent of price" if k["on"] == "tobacco" else "points"
            elif k.get("service") == "meals": u = "meals a day"
            else: us = [x for x in us if x != "meals a day"]; u = best(f"Decision: {whole}\nIn what is \"{(r.get('amount') or [[0, 0, '']])[0][2].strip()}\" measured?", {x: UNIT[x] for x in us})
            l["amount"] = v; l["unit"] = u
        if r.get("inspectors"): l["inspectors"] = r["inspectors"][0][0]
        for x in ("from", "until"):
            if r.get(x): l[x] = r[x][0][1] or r[x][0][0]
        if r.get("age"):
            g = sorted(x[0] for x in r["age"]); low = whole.lower()
            if len(g) > 1: w["age"] = [g[0], g[-1]]
            else:
                v = g[0]; up = best(f"Decision: {whole}\nWho is meant?", {"o": f"people of {v} and older", "y": f"people of {v} and younger"}) == "o"; out = re.search(rf"\b(over|above|older than|more than|under|below|younger than|less than|über|unter)\s+(the age of )?{v}\b", low); w["age"] = [v + bool(out), 120] if up else [0, v - bool(out)]
        for x in ("income_below", "income_above"):
            if r.get(x): v = r[x][0][0]; u = best(f"Decision: {whole}\nIn what is the income limit \"{r[x][0][2].strip()}\" measured?", {"dollars a day": "dollars a day", "percent of usual": "times or percent of what people usually have"}); w[x] = [v * 100 if u == "percent of usual" and v < 20 else v, u]
        if r.get("only_if"): v, _, sn = r["only_if"][0]; l["only_if"] = [[best(f"Decision: {whole}\nWhat is meant by \"{sn.strip()}\"?", FIG, 3), best(f"Decision: {whole}\nWhen does it apply?", {"above": f"while it is above {v}", "below": f"while it is below {v}"}), v]]
        if "place" in can:
            x = best(f"Decision: {whole}\nFor which places is it?", {"all": "the whole country, or no place is named", "town": "only towns and cities", "country": "only villages and the countryside"})
            if x != "all": w["place"] = x
        if k.get("service") == "meals" and best(f"Decision: {whole}\nWho gets the meals?", {"p": "children at school", "a": "everybody or others"}) == "p": w["pupils"] = True
        if w: l["who"] = w
        L.append(l)
    return L, log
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
    m = Mind(sys.argv[1], ctx=6144); out = sys.argv[2]; cases = {"dev": T.DEV, "final": T.C}.get(sys.argv[3]) or [(x["text"], x["laws"]) for x in json.load(open("tests/" + sys.argv[3] + ".json")) if not x.get("drop")]; O = json.load(open(out)) if pathlib.Path(out).exists() else {"model": sys.argv[1]}
    for mode in sys.argv[4:]:
        R = []; t0 = time.time()
        for t, gold in cases:
            s = time.time(); p = ""
            if mode in ("ask", "roles"): L, p = (ask if mode == "ask" else roles)(m, t)
            elif mode == "steps":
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
