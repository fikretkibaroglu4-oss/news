#!/usr/bin/env python3
"""law.py people.json vparty.RData: RESEARCH PROTOTYPE, not game code. The step between AI and simulation: one reading of a law (fields, no sizes beyond what the player wrote),
worked out in every country from what that country has. Nothing here knows any law by name; a law is a mechanism, people or things, and the player's own numbers.
Answers four separate questions: can the state do it, can it pay, who gains and loses, would parliament pass it. All behaviour sizes marked D are judgement."""
import json, math, sys, re
from statistics import NormalDist, median
N = NormalDist(); P = json.load(open(sys.argv[1]))
game = json.load(open("../../game/data/countries.json"))["countries"]
AGES = [(0, 14), (15, 24), (25, 59), (60, 64), (65, 99)]

# ---- what a country has: people by age, fifth of income and place, and things that can be counted ----
class Land:
    def __init__(s, c):
        f = lambda k, o=None: P[k].get(c, [o])[0]
        s.c = c; s.pop = f("pop"); s.gdp = f("gdp"); s.head = s.gdp / s.pop; s.price = s.gdp / f("ppp"); s.emp = f("emp") / 100; s.tax = (game[c]["facts"]["levels"].get("revenue", {}) or {}).get("v") or f("tax", 15)
        s.able = 0.35 + 0.0065 * (f("ce") or 40); s.net = (f("net") or 50) / 100
        kids, old, late = f("kids") / 100, f("old") / 100, f("p60f") / 100; mid = 1 - kids - old - late; young = mid * .2 if kids < .2 else mid * (.2 + (kids - .2))
        age = [kids, young, mid - young, late, old]; u = f("urban") / 100
        s.live = (f("cons") or 60) / 100 * s.head                         # what an average person lives on
        top = f("q5") / 100; s.sig = N.inv_cdf(.8) - N.inv_cdf(1 - top)     # one lognormal curve through the share of the richest fifth
        sh = [f("q%d" % i) / 100 for i in range(1, 6)]
        s.cells = []
        for a, w in enumerate(age):
            for q in range(5):
                for town in (0, 1):
                    tilt = 1 + (.12 * (2 - q) if a == 0 else -.03 * (2 - q)) ; place = u * (1 + .2 * (q - 2) * (1 - u)); place = min(.99, place)
                    s.cells.append(dict(age=AGES[a], q=q, town=town, n=s.pop * w * .2 * tilt * (place if town else 1 - place), inc=sh[q] * 5 * s.live))
        z = s.pop / sum(x["n"] for x in s.cells)
        for x in s.cells: x["n"] *= z
        adults = sum(x["n"] for x in s.cells if x["age"][0] >= 15); s.adults = adults; s.worker = s.gdp / (s.emp * adults)
        s.wage = .45 * s.worker                                            # D: pay of a simple job, all costs, against output per worker
    def below(s, line): return N.cdf((math.log(max(line, 1e-9) / s.live) + s.sig ** 2 / 2) / s.sig)   # share of people living on less than this
    def things(s, k):
        """How many there are, what one is worth or costs a year, and whose they are by fifth. D unless said."""
        own = [.01, .03, .08, .2, .68]
        if k == "homes beyond the second": return s.pop / 3.0 * .03, 5.5 * s.head * 2.2, own
        if k == "water companies": return 1, .006 * s.gdp / .05, [0, 0, .02, .08, .9]           # yearly turnover about .6% of output, worth twelve times what it earns on that
        if k == "bread": return s.pop, .05 * s.live * (1 - .4 * min(1, s.head / 50000)), None
        return None

def who(l, x, w):
    """Share of a cell that is meant."""
    lo, hi = w.get("age", (0, 99)); a, b = x["age"]; b2 = min(b, 84)
    f = max(0, min(hi, b2) - max(lo, a) + 1) / (b2 - a + 1)
    if "town" in w and x["town"] != w["town"]: f = 0
    if "below" in w:
        p = l.below(w["below"]) * 5 - x["q"]; f *= max(0, min(1, p))
    return f

def unit_cost(l, what):
    """One of something for one person for a year, from work and goods at local prices: hours of simple work, and goods in international dollars."""
    work, goods = {"a meal every school day": (1 / 90, 180 * .6), "a doctor within reach": (1 / 700, 15)}[what]
    return work * l.wage + goods * l.price

def work_out(l, m):
    """One measure. Returns money a year for the state, gain or loss per cell, what it touches, and what it needs."""
    gain = [0.0] * len(l.cells); cost = 0; touch = []; note = []; n = 0; once = 0
    sh = [who(l, x, m.get("who", {})) for x in l.cells]; n = sum(a * x["n"] for a, x in zip(sh, l.cells))
    reach = l.able
    if m["do"] == "give":
        if m["what"] == "money": each = m["amount"] * (12 if m.get("every") == "month" else 1)
        elif m["what"] == "the usual pension": each = .45 * l.wage / .45 * .5      # D: a pension is about half a simple wage where one is paid
        else: each = unit_cost(l, m["what"])
        cover = min(1, l.tax / 30) if m["what"] == "the usual pension" else 1       # pensions reach few people where few pay into them
        cost = n * each * reach * cover
        for i, x in enumerate(l.cells): gain[i] = sh[i] * each * reach * cover / x["inc"]
        touch = [("poverty", "down")] + ([("schooling", "up")] if "school" in m["what"] else [])
    elif m["do"] == "tax":
        k, worth, own = l.things(m["what"]); part = 1 - m.get("free_share", lambda l: 0)(l)
        base = k * worth * part; flee = math.exp(-6 * m["rate"])                    # D: what stays when owners sell, hide or split
        cost = -base * m["rate"] * reach * flee; n = k * part
        for i, x in enumerate(l.cells): gain[i] = cost * own[x["q"]] / (l.pop * .2) / x["inc"]
        touch = [("housing", "better, slowly")]; note.append("owners sell or hide %d%% of them" % (100 - 100 * flee))
    elif m["do"] == "cap price":
        k, spent, _ = l.things(m["what"]); cut = 1 - m["to"]
        if m.get("paid_by") == "the state": cost = k * spent * cut * 1.1; short = 0
        else: short = min(.9, .6 * cut * 2); note.append("nobody pays the difference: about %d%% less on the shelves, and a second market" % (100 * short))
        for i, x in enumerate(l.cells):
            part = .05 * (1.9 - .35 * x["q"]) * (spent / (.05 * l.live)); gain[i] = part * (cut - 2 * short * m.get("bite", .5))
        touch = [("food prices", "down" if not short else "down on paper")]; n = l.pop
    elif m["do"] == "forbid":
        cost = n * l.net * .0015 * l.wage; n *= l.net; touch = m.get("touch", []); note.append("no agreed evidence of what it does" if not touch else "")
        for i, x in enumerate(l.cells): gain[i] = -.01 * sh[i] * l.net
    elif m["do"] == "take over":
        k, worth, own = l.things(m["what"]); once = worth * m["paid"]
        for i, x in enumerate(l.cells): gain[i] = -worth * (1 - m["paid"]) * own[x["q"]] / (l.pop * .2) / x["inc"] / 5
        touch = [("water", "depends on what is spent on it after"), ("lenders", "trust less" if m["paid"] < .8 else "hardly react")]; n = l.pop
    elif m["do"] == "institution":
        cost = .00002 * l.gdp; touch = [("corruption", "down where courts are free")]; n = l.pop
    return dict(n=n, cost=cost, once=once, gain=gain, touch=touch, note=[x for x in note if x])

# ---- what parties think: where the law lies, from its mechanism and who gains; where a party lies, from V-Party ----
def lies(l, m, r):
    """Left (-) or right (+) in the economy, liberal (-) or strict (+) on how people live, against those in power (+)."""
    g = [sum(a * x["n"] for a, x in zip(r["gain"], l.cells) if x["q"] == q) / (l.pop * .2) for q in range(5)]
    econ = -math.tanh(40 * (g[0] - g[4])) - 1.0 * (m["do"] in ("take over", "cap price")) - .6 * math.tanh(max(0, r["cost"]) / l.gdp * 40)
    return econ, .6 * (m["do"] == "forbid"), .8 * (m["do"] == "institution")
def parliament(l, V, m, r):
    v = V[(V.country_text_id == l.c) & V.v2paseatshare.notna() & V.v2pariglef.notna()]
    if v.empty: return None
    v = v[v.year == v.year.max()]; e, s, a = lies(l, m, r); yes = tot = 0; say = []
    heavy = max(0, r["cost"]) / l.gdp * 100 / max(3, l.tax) * 6              # what it costs against what the state takes in
    for p in v.itertuples():
        out = p.v2pagovsup == 3
        like = .55 * e * p.v2pariglef + .35 * s * -(p.v2paculsup if p.v2paculsup == p.v2paculsup else 0) + a * ((p.v2paanteli or 0) * .5 + (1 if out else -.8)) - heavy - (.25 if out else -.35)
        pr = 1 / (1 + math.exp(-1.6 * like)); yes += pr * p.v2paseatshare; tot += p.v2paseatshare; say.append((p.v2paseatshare, p.v2paenname[:28], round(pr, 2)))
    return yes / tot, int(v.year.max()), sorted(say, reverse=True)[:3]

LAWS = [
 ("Every child up to 14 gets a free hot lunch on school days.", dict(do="give", what="a meal every school day", who={"age": (5, 14)})),
 ("Anyone living on less than 3 dollars a day gets 50 dollars a month.", dict(do="give", what="money", amount=50, every="month", who={"below": 3 * 365})),
 ("The state pension starts at 60.", dict(do="give", what="the usual pension", who={"age": (60, 64)})),
 ("Whoever owns more than two homes pays 2 percent of the value of the others every year, except in villages.", dict(do="tax", what="homes beyond the second", rate=.02, free_share=lambda l: sum(x["n"] for x in l.cells if not x["town"]) / l.pop * .6)),
 ("Bread may cost no more than 70 percent of what it costs today.", dict(do="cap price", what="bread", to=.7)),
 ("The same, and the state pays bakers the difference.", dict(do="cap price", what="bread", to=.7, paid_by="the state")),
 ("Nobody under 16 may have an account on social media.", dict(do="forbid", what="accounts", who={"age": (8, 15)})),
 ("The state takes over the water companies and pays the owners a third of what they are worth.", dict(do="take over", what="water companies", paid=.33)),
 ("A court of citizens drawn by lot can dismiss any minister who took a bribe.", dict(do="institution", what="court"))]

if __name__ == "__main__":
    import pyreadr
    V = list(pyreadr.read_r(sys.argv[2]).values())[0]
    lands = {}
    for c in game:
        try: lands[c] = Land(c)
        except (TypeError, KeyError, ValueError, ZeroDivisionError): pass
    print("%d of %d countries have all figures here\n" % (len(lands), len(game)))
    show = ["DEU", "USA", "BRA", "IND", "NGA", "BDI"]
    for t, m in LAWS:
        print("##", t); allc = []
        for c, l in lands.items():
            r = work_out(l, m); allc.append((100 * r["cost"] / l.gdp, c))
            if c in show:
                g = [100 * sum(a * x["n"] for a, x in zip(r["gain"], l.cells) if x["q"] == q) / (l.pop * .2) for q in range(5)]; par = parliament(l, V, m, r)
                print("  %s %8.2fm  %+7.3f%% of GDP (%4.1f%% of what the state takes in)%s  poorest %+6.1f%% middle %+5.1f%% richest %+5.1f%%  yes %s %s %s" % (c, r["n"] / 1e6, 100 * r["cost"] / l.gdp, 100 * r["cost"] / l.gdp / l.tax * 100, "  once %.2f%%" % (100 * r["once"] / l.gdp) if r["once"] else "", g[0], g[2], g[4],
                      "%2.0f%% (%d)" % (100 * par[0], par[1]) if par else "no data", "; ".join("%s: %s" % x for x in r["touch"]), "; ".join(r["note"])))
        v = sorted(allc); print("  all: %.3f%% (%s) .. median %.3f%% .. %.2f%% (%s) of GDP\n" % (*v[0], median(x[0] for x in v), *v[-1]))
