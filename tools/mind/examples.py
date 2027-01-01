"""Writes the examples the language model is trained on: examples.py TITLES.json OUT.jsonl
TITLES.json comes from the game (game/tests/titles.gd): every decision with its title, and the phrases of tools/ai/phrases.txt with a direction.
Two tasks. Neither knows an id of the game, only plain titles, so that new or changed decisions need no new training:
  judge       does this decision do what was asked, in the same direction? Yes or No
  understand  what does the last message of a conversation mean? its kind, and one sentence that stands on its own"""
import json, os, random, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); R = random.Random(7)
D = json.load(open(sys.argv[1])); T = D["titles"]
JUDGE = "Does the decision do what was asked, in the same direction? Answer Yes or No."
UNDERSTAND = "Say what the last message means: its kind, and one sentence that can be understood without the conversation."

# --- Phrases with the decision they mean ------------------------------------------------
flips = {}
for l in open(f"{HERE}/flips.txt"):
    if l[0] != "#" and ":" in l: k, v = l.split(":"); flips[k] = v.split()
P = {}
for k, v in D["phrases"].items():
    f = flips.get(k, [])
    for i, p in enumerate(v):
        if f"x{i}" in f: continue
        s = p[0] if str(i) not in f else ("-" if p[0] == "+" else "+")
        if k + s in T: P.setdefault(k + s, []).append(p[1:])
for l in open(f"{HERE}/../ai/phrases.txt"):
    if re.match(r"[AP]:", l): k, v = l.rstrip("\n").split(": ", 1); P.setdefault(k, []).extend(v.split(" | "))
none = []
for l in open(f"{HERE}/meaning.txt"):
    if l[0] == "#" or ": " not in l: continue
    k, v = l.rstrip("\n").split(": ", 1)
    if k == "none": none = v.split(" | ")
    else: P.setdefault(k, []).extend(v.split(" | "))
# Money for something, said in many ways.
for k, t in T.items():
    m = re.match(r"(More|Less) money for (.*)", t)
    if not m: continue
    n = m[2].replace("defence spending", "the army")
    up = ["spend more on {n}", "we spend too little on {n}", "{n}: we need more of it", "put more money into {n}", "stop cutting {n}", "double what we spend on {n}"]
    down = ["spend less on {n}", "we spend too much on {n}", "stop wasting money on {n}", "cut {n}", "halve what we spend on {n}", "no more money for {n}", "{n} costs too much"]
    P.setdefault(k, []).extend(x.format(n=n) for x in (up if m[1] == "More" else down))
NOUN = {"farming": ["farm subsidies", "subsidies for farmers"], "culture": ["museums and theatres", "opera houses"], "space": ["rockets", "the space agency"], "roads": ["motorways", "road building"], "transport": ["buses and trains"], "foreign_aid": ["development projects abroad"], "housing": ["council housing"], "families": ["child benefits"], "tech": ["subsidies for tech firms"], "jobs": ["job creation schemes"], "care": ["nursing homes"], "broadband": ["fibre networks"]}
for k, ns in NOUN.items():
    for n in ns:
        P[k + "+"] += [f"more {n}" if not n.startswith("the ") else f"support {n}", f"we spend too little on {n}", f"put more money into {n}"]
        if k + "-" in P: P[k + "-"] += [f"no more {n}", f"stop paying for {n}", f"we spend too much on {n}", f"stop wasting money on {n}"]
# What changes nothing, or asks for the opposite by saying no.
STAY = ["do not touch {n}", "leave {n} as it is", "keep {n} the same", "no changes to {n}", "hands off {n}", "{n} should stay as it is"]
THING = {"pensions": "pensions", "schools": "schools", "income_tax": "the income tax", "sales_tax": "the sales tax", "defence": "the army", "health": "health care", "minimum_wage": "the minimum wage", "immigration": "immigration", "guns": "our gun laws", "rent": "rents", "unions": "the unions", "farming": "farm subsidies", "pension_age": "the retirement age", "policing": "the police", "support": "social benefits", "nature": "the nature reserves", "courts": "the courts", "tariffs": "our tariffs", "interest": "interest rates", "prisons": "the prisons"}

# Decisions that partly do the same. They are never used as a wrong answer for one another.
KIN = [{"wealth_tax+", "income_tax+", "business_tax+"}, {"wealth_tax-", "income_tax-", "business_tax-", "sales_tax-"}, {"housing+", "P:homes", "rent+", "support+"}, {"transport+", "P:rail", "investment+", "fuel_prices-"}, {"roads+", "investment+"}, {"clean_energy+", "P:solar", "pollution+", "oil_gas-", "nature+", "nuclear_power+"},
    {"research+", "P:science", "tech+", "universities+", "space+"}, {"health+", "P:hospital", "care+"}, {"courts+", "P:courts"}, {"oversight+", "P:archive", "lobbying+", "elections+", "courts+"}, {"defence+", "P:base", "conscription+"}, {"disasters+", "P:defence_net"}, {"spending-", "civil_service-", "investment-", "support-", "public_pay-"}, {"spending+", "investment+", "jobs+", "interest-"},
    {"support+", "household_debt+", "basic_income+", "food_prices+", "fuel_prices+", "pensions+", "minimum_wage+"}, {"immigration+", "integration+"}, {"immigration-", "integration-"}, {"equality+", "liberties+", "unions+"}, {"liberties-", "online+", "intelligence+", "emergency+", "elections-", "courts-"}, {"liberties+", "online-", "intelligence-", "emergency-"}, {"foreign_aid+", "A:aid"}, {"policing+", "prisons+", "drugs+", "emergency+", "intelligence+", "defence+"},
    {"small_business+", "business_tax-", "pollution-", "unions-", "banks-", "tech+"}, {"schools+", "families+", "universities+"}, {"care+", "pensions+", "families+"}, {"P:power", "nuclear_power+", "investment+", "P:solar", "oil_gas+"}, {"broadband+", "investment+", "online-"}, {"P:water", "investment+", "pollution+", "health+"}, {"working_hours+", "unions+"}, {"working_hours-", "unions-", "pension_age+"}, {"amnesty-", "defence+"}, {"A:protest", "A:ultimatum", "A:sanctions"}, {"A:covert", "A:sanctions"}, {"A:mediate", "A:ceasefire"}, {"regions+", "civil_service-"}, {"culture+", "tourism+"}, {"banks+", "household_debt+"}, {"cyber+", "intelligence+"}, {"animals+", "nature+", "farming-"}, {"privatise+", "spending-"}, {"fuel_prices-", "pollution+", "oil_gas-"}, {"public_pay+", "health+", "schools+", "policing+", "civil_service+"}, {"interest+", "spending-"}]
kin = lambda a, b: any(a in k and b in k for k in KIN)
# Decisions that share words or a field, and are easily taken for one another.
NEAR = [["immigration", "integration", "tourism", "foreign_aid", "A:aid"], ["income_tax", "business_tax", "sales_tax", "wealth_tax", "tariffs", "fuel_prices"], ["schools", "universities", "families", "research"], ["health", "care", "pensions", "disasters", "pension_age"], ["defence", "policing", "intelligence", "conscription", "guns", "amnesty", "emergency", "P:base", "nuclear_weapons", "A:declare_war"], ["courts", "prisons", "drugs", "oversight", "lobbying", "elections", "liberties", "online"], ["banks", "interest", "household_debt", "spending", "investment", "basic_income"],
    ["housing", "rent", "food_prices", "fuel_prices", "minimum_wage", "support"], ["transport", "roads", "P:rail", "broadband", "P:port", "investment"], ["clean_energy", "nuclear_power", "oil_gas", "pollution", "nature", "farming", "animals", "P:solar", "P:power"], ["jobs", "unions", "working_hours", "small_business", "tech", "public_pay", "civil_service", "privatise"], ["A:visit", "A:trade_deal", "A:defence_pact", "A:mediate", "A:protest", "A:sanctions", "A:ultimatum", "A:lift_sanctions", "A:ceasefire", "A:covert", "A:ask_arms", "A:return_land"], ["regions", "elections", "civil_service", "courts"], ["culture", "tourism", "space", "P:science", "equality"]]
bare = lambda k: k.rstrip("+-")
LANDS = "France Poland Japan Brazil Kenya Canada India Mexico Turkey Italy Spain Egypt Vietnam Sweden Ukraine Iran Russia China Israel Nigeria Chile Greece Ethiopia Peru Indonesia Morocco Norway Iraq Cuba Nepal".split()
PRE = ["", "", "", "", "", "", "please ", "we should ", "I want to ", "let's ", "we have to ", "can you ", "I think we should ", "time to "]
VERB = re.compile(r"^(raise|cut|lower|reduce|increase|ban|build|fund|stop|end|support|help|make|let|give|pay|hire|tax|limit|protect|close|open|allow|abolish|legalise|cap|freeze|invest|spend|put|create|fight|introduce|expand|improve|repair|privatise|nationalise|sell|scrap|impose|lift|send|strengthen|weaken|regulate|deregulate|trim|double|halve|bring|get|take|keep|free|start|cancel|buy|release|punish|offer|negotiate|promote|attract|extend|subsidise|loosen|simplify|recruit|modernise|shrink|hold|change|switch|forbid|pardon|resign|sign|threaten|attack|declare|invade|visit|condemn)\b")

def land(t, c): return re.sub(r"\btheir\b", c + "'s", re.sub(r"\b(them|there|they)\b", c, t, count=1), count=1) if re.search(r"\b(them|their|there|they)\b", t) else f"{c}: {t}" if R.random() < .3 else f"{t}, {c}"
def dress(t):
    if VERB.match(t): t = R.choice(PRE) + t
    x = R.random()
    if x < .45: t = t[0].upper() + t[1:]
    if R.random() < .25: t += R.choice([".", "!", "."])
    return t

out = []
def judge(order, title, yes): out.append({"task": "judge", "s": JUDGE, "u": f"Order: {order}\nDecision: {title}", "a": "Yes" if yes else "No"})
keys = list(T)
for k, ps in P.items():
    if k not in T: continue
    for p in sorted(set(ps)):
        for again in range(2):
            o = dress(land(p, R.choice(LANDS)) if k[:2] == "A:" else p)
            judge(o, T[k], True)
            opp = bare(k) + ("-" if k[-1] == "+" else "+")
            if opp in T and opp != k: judge(o, T[opp], False)
            near = [x + s for g in NEAR if bare(k) in g for x in g if x != bare(k) for s in ("+", "-", "") if x + s in T and not kin(k, x + s)]
            for x in R.sample(near, min(1 + again, len(near))): judge(o, T[x], False)
            if again == 0:
                x = R.choice(keys)
                if bare(x) != bare(k) and not kin(k, x): judge(o, T[x], False)
for p in none:
    for x in R.sample(keys, 7): judge(dress(p), T[x], False)
for k, n in THING.items():
    for s in STAY:
        o = dress(s.format(n=n))
        for d in "+-":
            if k + d in T: judge(o, T[k + d], False)
njudge = len(out)

# --- Conversations ------------------------------------------------------------------------
def say(hist, msg, kind, means):
    lines = [("You: " if i % 2 == 0 else "Adviser: ") + h for i, h in enumerate(hist)]
    means = re.sub(r"\s+", " ", means).strip(); means = means[0].upper() + means[1:]
    x = R.random(); msg = msg[0].upper() + msg[1:] if x < .5 else msg
    out.append({"task": "understand", "s": UNDERSTAND, "u": "\n".join(lines + ["You: " + msg]), "a": f"{kind} | {means}"})
ACT = [(k, p) for k, ps in P.items() if k in T and k[:2] != "A:" for p in sorted(set(ps)) if VERB.match(p)]
CPL = [(k, p) for k, ps in P.items() if k in T and k[:2] != "A:" for p in sorted(set(ps)) if not VERB.match(p)]
FOR = [(k, p) for k, ps in P.items() if k[:2] == "A:" for p in sorted(set(ps)) if re.search(r"\bthem\b", p)]
TT = [t for k, t in T.items() if k[:2] not in ("A:", "P:")]
M = {"approval": ["my popularity", "what voters think of me", "my chances with voters", "the polls", "my approval"], "unemployment": ["jobs", "the unemployed", "unemployment"], "inflation": ["prices", "inflation", "the cost of living"], "the budget": ["the budget", "the deficit", "our finances", "what it costs"], "growth": ["the economy", "growth"], "public debt": ["the debt", "what we owe"], "stability": ["stability", "calm in the country", "unrest"]}
m = lambda: (lambda k: (k, R.choice(M[k])))(R.choice(list(M)))
lc = lambda t: t[0].lower() + t[1:]
cap = lambda t: t[0].upper() + t[1:]
VERDICT = ["It makes little difference either way.", "I would not. It costs more than it brings.", "Yes, though the gain is small.", "That is possible. It costs 0.4 points of the budget.", "I would advise against it. Approval would fall by 1.2 points.", "Yes. It helps more than it hurts.", "The deficit would shrink by 0.6 points, but growth would fall by 0.3 points.", "Your voters would like it, but it makes the deficit larger.", "The legislature would probably reject it."]
OFFER = ["Do you want to decide this?", "Shall I prepare it?", "Do you want me to do this?"]
def q(p): return R.choice(["Should we {p}?", "What if we {p}?", "Would it help to {p}?", "Is it a good idea to {p}?"]).format(p=p)
def opening():
    k, p = R.choice(ACT); return k, p, ([q(p), R.choice(VERDICT)] if R.random() < .5 else [cap(p), R.choice(VERDICT + OFFER)])
N = 260
for i in range(N):
    k, p, h = opening()
    for _ in range(2):
        g, w = m(); say(h, R.choice(["what would that do to {w}?", "and {w}?", "how would that affect {w}?", "what does it mean for {w}?", "is that bad for {w}?", "ok but what about {w}", "does it hurt {w}?"]).format(w=w), "judge", f"What would happen to {g} if we {p}?")
    c, l = R.choice([("but only a little", "only a little"), ("make it smaller", "only a little"), ("more gently please", "only a little"), ("not so much", "only a little"), ("half of that", "only a little"), ("go further", "a lot"), ("make it bigger", "a lot"), ("no, much more than that", "a lot"), ("all the way", "a lot"), ("step by step", "slowly"), ("but slowly", "slowly")])
    say(h, c, "order", f"{p}, {'but ' + l if l != 'a lot' else l}")
    c, l = R.choice([("and if we did it more gently?", "only a little"), ("what if we do less of it?", "only a little"), ("would a smaller step be better?", "only a little"), ("and if we went further?", "a lot"), ("what about a much bigger step?", "a lot")])
    say(h, c, "judge", f"Should we {p}, {'but ' + l if l != 'a lot' else l}?")
    say(h, R.choice(["do it", "yes", "ok go ahead", "yes please", "let's do that", "fine, do it", "agreed", "sounds good, do it", "go for it", "alright then"]), "order", p)
    say(h, R.choice(["no", "forget it", "better not", "no, leave it", "never mind", "i changed my mind", "ok then not", "drop it"]), "no", f"Do not {p}")
    say(h, R.choice(["why?", "why is that?", "how come?", "what makes you think so?", "explain that", "i don't get it, why?", "what is the reason?"]), "explain", f"Why would it have that effect to {p}?")
    say(h, R.choice(["how long would that last?", "how long does it take?", "when would we notice?", "how soon does it work?"]), "judge", f"How long does it take until we notice it if we {p}?")
    say(h, R.choice(["who would be against it?", "who will hate me for this?", "would parliament pass it?", "can i get that through?", "what do my ministers say?"]), "judge", f"Who would be against it if we {p}?")
    say(h, R.choice(["what else could i do?", "is there a better way?", "any alternatives?", "what would be better?", "something else then?", "other ideas?"]), "how", f"What could we do instead, if we do not {p}?")
    say(h, R.choice(["i can't afford that", "we don't have the money for it", "too expensive", "and without spending money?", "is there something cheaper?"]), "how", f"What could we do instead that does not hurt the budget, if we do not {p}?")
    k2, p2 = R.choice(ACT)
    say(h, R.choice(["no, {p} instead", "actually {p} instead", "i would rather {p}", "then {p}", "forget that, {p}", "hmm no. {p}"]).format(p=p2), "order", p2)
    say(h, R.choice(["and if we {p} instead?", "would it be better to {p}?", "or should we {p}?", "what about this: {p}?"]).format(p=p2), "compare", f"Is it better to {p2} than to {p}?")
    k3, c3 = R.choice(CPL); say(h if R.random() < .6 else [], c3, "order", c3)
    say(h if R.random() < .6 else [], dress(p2), "order", p2)
    say([h[0], R.choice(VERDICT), R.choice(["hm", "ok", "i see", "interesting"]), "What would you like to do?"], R.choice(["do that", "let's do it then", "do what we talked about", "ok do it"]), "order", p)
    # Three offers
    t3 = R.sample(TT, 3); lst = [R.choice(["What should I do next?", "Any ideas?", "How do I get more votes?", "What would help the economy?"]), R.choice(["{}, {}, or {}.", "You could choose between these: {}, {}, {}.", "1. {} 2. {} 3. {}"]).format(*t3)]
    n = R.randrange(3); say(lst, R.choice([["the first one", "the first", "number one", "the first idea sounds good"], ["the second one", "the second", "number two", "take the middle one"], ["the third one", "the last one", "number three", "the last idea"]][n]), "order", t3[n])
    n = R.randrange(3); say(lst, R.choice(["what would the {} one do to {}?", "how does the {} one affect {}?"]).format(["first", "second", "third"][n], "my approval"), "judge", f"What would happen to approval with this: {t3[n]}?")
    n = R.randrange(3); say(lst, R.choice(["not the {}", "anything but the {}", "the {} is out of the question"]).format(["first", "second", "last"][n]), "how", f"What should we do next, but not this: {t3[n]}?")
    # Countries
    k4, p4 = R.choice(FOR); a, b = R.sample(LANDS, 2); p4a, p4b = land(p4, a), land(p4, b); h4 = [cap(p4a), R.choice(VERDICT + OFFER)]
    say(h4, R.choice([f"no, {b}", f"i meant {b}", f"not {a}, {b}", f"{b} instead"]), "order", p4b)
    say(h4, R.choice([f"the same for {b}", f"do that with {b} too", f"and {b} as well", f"{b} too"]), "order", p4b)
    say(h4, R.choice(["and what about our trade?", "what does that do to our trade?", "what will that cost our exporters?"]), "judge", f"What would happen to trade if we {p4a}?")
    a, b = R.sample(LANDS, 2)
    say([R.choice([f"What does {a} think of us?", f"How are relations with {a}?"]), R.choice(["They are an ally. Relations stand at 70.", "Relations are cool, at minus 12.", "They are friendly."])], R.choice([f"and {b}?", f"what about {b}?", f"and {b}", f"same question for {b}"]), "state", f"What does {b} think of us?")
    say([f"What does {a} think of us?", "Relations are cool, at minus 12."], R.choice(["how do i change that?", "how can i improve it?", "what can i do about it?"]), "how", f"How do we improve relations with {a}?")
    # Causes and figures
    g, w = m(); g2, w2 = m()
    while g2 == g: g2, w2 = m()
    hw = [f"Why is {g} {R.choice(['falling', 'rising', 'so high', 'so low'])}?", R.choice([f"Your decision “{R.choice(TT)}” cost 2.0 points.", "Mostly energy prices, 0.9 points.", "Weak growth, mostly."])]
    say(hw, R.choice([f"and {w2}?", f"what about {w2}?", f"and why {w2}?"]), "why", f"Why is {g2} changing?")
    say(hw, R.choice(["what can i do about it?", "how do i fix that?", "how do i turn that around?", "so what now?", "can we stop that?"]), "how", f"How do we improve {g}?")
    dt = R.choice(TT); hd = [f"Why is {g} getting worse?", f"Your decision “{dt}” cost {R.choice(['1.1', '2.0', '3.5'])} points."]
    say(hd, R.choice(["then take it back", "undo that", "reverse it", "i want to take that back", "ok then cancel it", "get rid of it again"]), "undo", f"Take back this decision: {dt}")
    say(hd, R.choice(["was it at least good for anything?", "did it bring anything?", "was it worth it?", "what did we get for it?"]), "memory", f"What came of this decision: {dt}?")
    hh = [f"How do I improve {g}?", f"{R.choice(TT)} would help most, but it costs the budget."]
    say(hh, R.choice([f"and without hurting {w2}?", f"but not at the expense of {w2}", f"{w2} must not suffer", f"only if {w2} stays as it is"]), "how", f"How do we improve {g} without hurting {g2}?")
    # Someone matters more
    who = R.choice(["students", "pensioners", "farmers", "workers", "young families", "business owners", "nurses", "tenants"])
    say(h, R.choice([f"but {who} matter most to me", f"my voters are mostly {who}", f"i care about {who}", f"and {who}, what would they say?"]), "judge", f"What would {who} think of it if we {p}?")
    # Not clear
    say(h if R.random() < .5 else [], R.choice(["do something about it", "make it better", "fix everything", "do the thing", "you know what i mean", "more", "less", "change it somehow", "the usual", "hmm", "do what is necessary with that", "take care of them", "handle the situation", "make them pay", "sort it out", "asdf", "blue", "that other thing we said", "no idea, something with money", "it is all wrong"]), "unclear", "It is not clear what is meant.")
    say(h if R.random() < .5 else [], R.choice(["hello", "thanks", "thank you, that helps", "good morning", "how are you?", "you are funny", "who are you?", "good work", "ok", "i see", "interesting", "haha", "what can you do?", "sorry", "see you tomorrow", "i am tired"]), "chat", "Small talk.")
# Concepts
THINGS = ["a deficit", "inflation", "a trade agreement", "a coalition", "the central bank", "a tariff", "the Gini index", "a debt brake", "a customs union", "public debt", "a central bank", "economic growth", "a sanction", "a proportional voting system", "a referendum", "stagflation", "an interest rate", "a budget surplus", "a veto", "progressive taxation", "a minimum wage", "quantitative easing", "a welfare state", "a subsidy", "privatisation", "a recession"]
for x in THINGS:
    for s in ["what is {x}?", "explain {x} to me", "what does {x} mean?", "i don't know what {x} is", "how does {x} work?"]: say([], s.format(x=x), "explain", f"What is {x}?")
for _ in range(220):
    k, p = R.choice(ACT); x = R.choice([("why do economists argue about this: {p}?", "What are the arguments for and against it to {p}?"), ("what speaks for and against it to {p}?", "What are the arguments for and against it to {p}?"), ("why would anyone {p}?", "What are the arguments for it to {p}?"), ("what are the downsides if we {p}?", "What are the arguments against it to {p}?"), ("do other countries {p}?", "What do other countries do about it: {p}?")])
    say([], x[0].format(p=p), "explain", x[1].format(p=p))
# Questions that stand on their own, from tools/ai/asks.txt
asks, lists = {}, {}
for l in open(f"{HERE}/../ai/asks.txt"):
    if l[0] == "#" or ": " not in l: continue
    k, v = l.rstrip("\n").split(": ", 1); (lists if k.startswith("list ") else asks)[k.replace("list ", "")] = v.split(" | ")
for k, ts in asks.items():
    if k == "none": continue
    for t in ts:
        for _ in range(5 if "{" in t else 2):
            s = t
            for w, f in (("{x}", lambda: R.choice(ACT)[1]), ("{y}", lambda: R.choice(ACT)[1]), ("{m}", lambda: R.choice(lists["figures"])), ("{n}", lambda: R.choice(lists["figures"])), ("{c}", lambda: R.choice(LANDS)), ("{q}", lambda: str(R.choice([3, 6, 12, 24])))): s = s.replace(w, f())
            _, _, h = opening(); say(h if R.random() < .35 else [], s + R.choice(["", "?"]), {"whatif": "judge"}.get(k, k), s + "?" if k != "advice" else "What should we do next?")
R.shuffle(out)
with open(sys.argv[2], "w") as f:
    for x in out: f.write(json.dumps(x) + "\n")
print(len(out), "examples,", njudge, "to judge,", len(out) - njudge, "to understand; yes", sum(x["a"] == "Yes" for x in out))
