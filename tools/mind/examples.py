"""Checks the hand-written examples and writes the training set: examples.py OUT_DIR [OLDER.jsonl]
Most of it is written by hand (gold*.txt, places.txt). To that come controlled changes of the same examples: other numbers, other spelling, a clause
added, two orders in one message. Nothing is invented by a program: every part was written by hand and the answer follows by rule.
Five tasks, none of which knows an id of a decision in the game:
  terms    what a message orders, offers or asks for, one line for each measure, or a question if something is left open
  meaning  what follows from a measure nobody prepared: why, whom it touches, what gets better and worse, who gains and who loses
  stakes   how hard a term is to give for one government and what it is worth to the other
  ideas    three measures for a goal without a means
  place    what something belongs to, and how much of it there is (the subjects and groups of game/data/content/society.json)
The form of every answer is checked, and so are hard facts: a number that is not in the message has to be looked at. Other words are free, because
understanding a text means saying more than it says."""
import glob, json, os, random, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); R = random.Random(11)
SOC = json.load(open(f"{HERE}/../../game/data/content/society.json"))
LAW = "Write down what the last message orders, in its own words. One line for each measure."
DEAL = "Write down what the last message offers and asks for, in its own words. One line for each term."
PLACE = "Say what this belongs to and how much of it there is."
MEAN = "Say what follows from this measure: why, whom it touches, what gets better and worse, who gains and who loses."
STAKE = "Say how hard this is to give and how much it is worth to get."
IDEAS = "Name three measures a government could take for this goal."
AREAS = "incomes jobs prices business health education housing safety order freedom fairness honesty environment defence community supply".split()
REACH = "all half many some few rare handful".split(); FELT = "strongly somewhat hardly".split(); NAMES = {g["name"] for g in SOC["groups"].values()}
LAWS = "pay spend save tax untax ban allow require cap own sell".split(); OFFICE = "talk force speak probe wait".split(); META = "wish question unclear unsure impossible repeal change".split()
MOVES = "propose accept refuse argue threaten ask leave greet unclear unsure".split()
DEALS = "money loan forgive trade supply arms troops leave protect unsanction visas research prisoners backing reform end peace vote join stay post".split()
FIELDS = "who what sum only except fund start end if why ask".split(); WHY = "past threat gain ties need".split()
GLUE = set("""a an the of to on in at by for from and or not no nobody nothing everyone who what which how that it its them they their our your his her we you us me my i is are was be been will would should can may must
 tax cuts sale fines profits borrowing double triple half third quarter twice thirds total now less more least most up rest people help sell one two in-kind against money costs pay paid cost company higher new""".split())
def words(t): return re.findall(r"[a-zà-ÿ0-9.,%']+", t.lower().replace("-", " "))
def stem(w): w = w.strip(".,'"); w = re.sub(r"'s$", "", w); return re.sub(r"(ies|ied|es|ed|ing|s|e|y|er|al)$", "", w) if len(w) > 4 else re.sub(r"s$", "", w)
def parse(line):
    side = ""; m = re.match(r"(we|they): (.*)", line)
    if m: side, line = m[1], m[2]
    p = [x.strip() for x in line.split(" | ")]; out = {"side": side, "do": p[0]}
    for x in p[1:]:
        k, v = x.split(": ", 1); assert k in FIELDS and k not in out and v, (line, k); out[k] = v
    return out
def tidy(line):
    """The fields always come in the same order."""
    if line == "=": return line
    p = parse(line); return (p["side"] + ": " if p["side"] else "") + p["do"] + "".join(f" | {k}: {p[k]}" for k in FIELDS if k in p)
DIGIT = {"two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10}
def check(kind, context, text, answer):
    have = {w.strip(".,'") for w in words(context + " " + text)}; have |= {str(DIGIT[w]) for w in have if w in DIGIT}; lines = answer.split("\n"); loose = []
    for i, l in enumerate(lines):
        if l == "=": assert i == 1 and len(lines) == 2; continue
        a = parse(l)
        if kind == "talks" and i == 0: assert a["do"] in MOVES, l
        elif kind == "talks": assert a["side"] and a["do"] in DEALS + LAWS + OFFICE, l
        else: assert not a["side"] and a["do"] in LAWS + OFFICE + META, l
        if a.get("why"): assert a["why"] in WHY, l
        loose += [w for k, v in a.items() if k not in ("side", "do") for w in (x.strip(".,'") for x in words(v)) if (re.match(r"\d", w) or w in DIGIT) and w not in have and str(DIGIT.get(w, "-")) not in have]
    return loose
def prompt(kind, parts):
    if kind == "amend": return LAW, "Draft:\n%s\nMessage: %s" % parts
    if kind == "context": return LAW, "%s\nMessage: %s" % parts
    if kind == "events": return LAW, "Situation: %s\nMessage: %s" % parts
    if kind == "talks": return DEAL, "Talks with %s\nOn the table:\n%s\nThey said: %s\nMessage: %s" % parts
    return LAW, "Message: %s" % parts
def read(path):
    kind = ""
    for n, l in enumerate(open(path), 1):
        l = l.rstrip("\n")
        if not l or l[0] == "#": continue
        if l[0] == "[": kind = l[1:-1]; continue
        if kind == "context": c, q, a = l.split(" || "); parts = (c, q)
        else: q, a = l.split(" || ")
        a = a.replace("\\n", "\n"); q = q.replace("\\n", "\n")
        if kind == "context": context = parts[0]
        elif kind == "amend": parts = tuple(q.split(" >> ")); context = parts[0]
        elif kind == "events": parts = tuple(q.split(" | ", 1)); context = parts[0]
        elif kind == "talks":
            who, rest = q.split(" | ", 1)
            table, rest = rest.split(" >> | ", 1) if " >> | " in rest else ((rest.split(" | ", 1)) if rest.startswith("nothing | ") else ("", rest))
            if not table: *t, said, text = rest.split(" | "); table = " | ".join(t); rest = said + " | " + text
            said, text = rest.split(" | ", 1); parts = (who, table, said, text); context = " ".join(parts[:3])
        else: parts = (q,); context = ""
        yield kind if kind != "doubt" else "laws", parts, context, "\n".join(tidy(x) for x in a.split("\n")), f"{os.path.basename(path)}:{n}"
# --- Controlled changes -----------------------------------------------------------------
NUM = re.compile(r"(?<![\w.,])(\d{1,3}(?:,\d{3})+|\d+(?:\.\d+)?)(?![\w]|[.,]\d)")
def renumber(parts, a):
    """Other amounts, the same in the message and in the answer. Years stay."""
    mine = {m for m in NUM.findall(parts[-1]) if m in NUM.findall(a) and not re.fullmatch(r"(19|20)\d\d|100", m)}
    if not mine: return None
    swap = {}
    for m in mine:
        v = float(m.replace(",", "")); f = R.choice([0.4, 0.5, 0.6, 1.5, 2, 2.5, 3, 4]); x = v * f
        x = round(x, 1) if v != int(v) else (max(2, round(x)) if v < 30 else round(x, -1 if v < 1000 else -2))
        if x == v: x += 1
        swap[m] = f"{int(x):,}" if "," in m else (f"{x:g}")
    f = lambda t: NUM.sub(lambda m: swap.get(m[1], m[1]), t)
    return tuple(f(p) for p in parts), f(a)
OPEN = ["ok so ", "listen, ", "I want this: ", "please ", "bro ", "new idea. ", "Right. ", "We do it like this: ", "my decision: ", "how about this: ", "Write this down: ", "From now on: ", "well, "]
def restyle(parts, a):
    t = parts[-1]; r = R.random()
    if r < 0.45: t = t.lower()
    if R.random() < 0.5: t = t.rstrip(".")
    if R.random() < 0.3 and len(t.split()) > 4: t = R.choice(OPEN) + (t[0].lower() + t[1:] if not t.startswith("I ") else t)
    if R.random() < 0.3: t = t.replace("'", "")
    return parts[:-1] + (t,), a
CLAUSE = [l.split(" || ") for l in '''The money comes from a tax on champagne. || fund | tax on champagne
Paid for by cuts to the secret service. || fund | cuts to the secret service
We borrow for it. || fund | borrowing
A levy on container ships pays for this. || fund | tax on container ships
Sell the old television tower to pay for it. || fund | sale of the old television tower
Finance it with higher duties on imported wine. || fund | tax on imported wine
No new debt: take it out of the road budget. || fund | cuts to the road budget
Speeding fines will cover it. || fund | fines for speeding
The gambling industry pays. || fund | tax on the gambling industry
Use the profits of the state oil company. || fund | profits of the state oil company
Funded by a one percent charge on share trading. || fund | tax on share trading, one percent
Close two embassies and use that money. || fund | cuts to two embassies
This starts in March. || start | March
Start next summer. || start | next summer
It takes effect in two years. || start | in two years
From 2028 on. || start | 2028
Not before the harvest is in. || start | the harvest is in
Only for the next five years. || end | five years
Until the end of my term. || end | the end of my term
This runs out after eighteen months. || end | eighteen months
It ends as soon as inflation is back under 4 percent. || end | inflation is back under 4 percent
Try it for one year. || end | one year
Only if growth stays above 2 percent. || if | growth stays above 2 percent
But only when the budget is in surplus. || if | the budget is in surplus
If oil costs more than 110 dollars, that is. || if | oil costs more than 110 dollars
In case the drought goes on. || if | the drought goes on
Not in the capital, though. || except | the capital
The islands are exempt. || except | the islands
Everywhere but in the border region. || except | the border region
Companies with fewer than ten people are left out. || except | companies with fewer than ten people
Only in towns under 20,000 inhabitants. || only | in towns under 20,000 inhabitants
Only for those who have lived here for three years. || only | those who have lived here for three years
This applies to people who earn less than 2,000 a month. || only | people who earn less than 2,000 a month
Anyone who wants it has to apply in person. || only | has to apply in person'''.split("\n")]
CLAUSE = [(t, *v.split(" | ")) for t, v in CLAUSE]
def extend(parts, a, tail=True):
    """One more clause, where the measure does not have that field yet."""
    if "\n" in a: return None
    p = parse(a); ok = [c for c in CLAUSE if c[1] not in p and not (c[1] == "fund" and p["do"] not in ("pay", "spend", "untax")) and not (c[1] in ("only", "except") and ("only" in p or "except" in p or p["do"] in OFFICE)) and not (c[1] in ("end", "start") and ("end" in p or "start" in p or "if" in p)) and not (c[1] == "if" and ("end" in p or "start" in p))]
    if p["do"] in META + ["wait", "speak"] or not ok: return None
    c = R.choice(ok); p[c[1]] = c[2]; t = parts[-1].rstrip()
    t = t + ("" if t[-1] in ".!?" else ".") + " " + c[0]
    return parts[:-1] + (t,), p["do"] + "".join(f" | {k}: {p[k]}" for k in FIELDS if k in p)
def main(out):
    os.makedirs(out, exist_ok=True); gold = []; bad = 0; seen = set()
    for f in [f"{HERE}/gold{x}.txt" for x in ("", "_laws", "_amend", "_talks", "_events", "_context")]:
        for kind, parts, context, a, at in read(f):
            try: loose = check(kind, context, parts[-1], a)
            except Exception as e: print("WRONG", at, repr(e)); bad += 1; continue
            if loose: print("NUMBER", at, loose, "<-", a.replace("\n", " // ")); bad += 1
            if (kind, parts) in seen: print("TWICE", at); bad += 1
            seen.add((kind, parts)); gold.append((kind, parts, a))
    dev = [g for i, g in enumerate(gold) if i % 12 == 5]; gold = [g for i, g in enumerate(gold) if i % 12 != 5]   # one in twelve is kept aside, to see how it goes
    made = []
    for kind, parts, a in gold:
        for f in (renumber, extend) if kind in ("laws", "events", "context") and len(parts) < 3 else (renumber,):
            x = f(parts, a)
            if x: made.append((kind, *restyle(*x)))
        made.append((kind, *restyle(parts, a)))
    laws = [g for g in gold if g[0] == "laws" and parse(g[2].split("\n")[0])["do"] in LAWS and "\n" not in g[2]]
    for i in range(160):   # two orders in one message
        x, y = R.sample(laws, 2); t, u = x[1][0].rstrip("."), y[1][0]
        u2 = u[0].lower() + u[1:] if not u.startswith("I ") else u
        made.append(("laws", (R.choice([f"{t}. {u}", f"{t}. And {u2}", f"{t}; {u2}", f"First: {t}. Second: {u}", f"{t}. Besides, {u2}", f"{t}\n{u}"]),), x[2] + "\n" + y[2]))
    rows = []
    for w, k in ((1, gold), (1, made)):
        for kind, parts, a in k:
            s, u = prompt(kind, parts); rows += [{"task": kind, "s": s, "u": u, "a": a}] * w
    place = []; kind = ""
    for l in open(f"{HERE}/places.txt"):
        l = l.strip()
        if not l or l[0] == "#": continue
        if l[0] == "[": kind = l[1:-1]; continue
        head, rest = l.split(": ", 1); i, size = head.split("|"); name = SOC["groups" if kind == "people" else "things"][i]["name"]
        for x in rest.split(", "):
            w, z = x.split("=") if "=" in x else (x, size); place.append((kind, w, name, z))
        if kind == "things":
            for w in R.sample(SOC["things"][i]["words"], min(4, len(SOC["things"][i]["words"]))):
                if not any(p[1] == w for p in place): place.append((kind, w, name, size))
    for k, w, n, z in place: rows.append({"task": "place", "s": PLACE, "u": ("People: " if k == "people" else "Subject: ") + w, "a": f"{n} | {z}"})
    lines = lambda f: [l.rstrip("\n").split(" || ") for l in open(f"{HERE}/{f}") if l.strip() and l[0] != "#"]
    more = 0
    for q, a in lines("gold_meaning.txt"):
        why, reach, felt, *four = a.split(" | "); assert len(four) == 4 and reach in REACH and felt in FELT, a
        for x in four[:2]: assert x == "-" or all(y in AREAS for y in x.split(", ")), a
        for x in four[2:]: assert x == "-" or all(y in NAMES for y in x.split(", ")), a
        ans = f"why: {why}. | reach: {reach} | felt: {felt} | better: {four[0]} | worse: {four[1]} | for: {four[2]} | against: {four[3]}"
        rows += [{"task": "meaning", "s": MEAN, "u": "Measure: " + x, "a": ans} for x in (q, q.lower())]; more += 1
    for q, a in lines("gold_stakes.txt"):
        why, give, get = a.split(" | "); assert {give, get} <= {"light", "serious", "great"}, a
        rows += [{"task": "stakes", "s": STAKE, "u": "Term: " + q, "a": f"why: {why}. | give: {give} | get: {get}"}] * 2; more += 1
    for c, q, a in lines("gold_ideas.txt"):
        a = "\n".join(tidy(x) for x in a.split(" // ")); assert a.count("\n") == 2 and all(parse(x)["do"] in LAWS + OFFICE for x in a.split("\n")), q
        rows += [{"task": "ideas", "s": IDEAS, "u": f"Country: {c}\nGoal: {x}", "a": a} for x in (q, q.lower())]; more += 1
    R.shuffle(rows); held = []; keep = []
    groups = {}
    for r in rows: groups.setdefault((r["task"], r["u"].lower()), []).append(r)
    for i, k in enumerate(sorted(k for k in groups if k[0] in ("meaning", "stakes", "ideas", "place"))):
        if i % 12 == 5: held.append(groups.pop(k)[0])
    rows = [r for g in groups.values() for r in g]
    for kind, parts, a in dev: s, u = prompt(kind, parts); held.append({"task": kind, "s": s, "u": u, "a": a})
    if len(sys.argv) > 2:   # a small part of the older task: does a prepared decision do what was asked?
        old = [json.loads(l) for l in open(sys.argv[2])]; rows += R.sample([x for x in old if x["task"] == "judge"], 600)
    R.shuffle(rows)
    with open(f"{out}/dev.jsonl", "w") as f: f.writelines(json.dumps(r, ensure_ascii=False) + "\n" for r in held)
    with open(f"{out}/train.jsonl", "w") as f: f.writelines(json.dumps(r, ensure_ascii=False) + "\n" for r in rows)
    print(len(rows), "rows,", len(held), "kept aside,", len(gold) + len(dev) + more, "written by hand,", len(made), "changed versions,", len(place), "places,", bad, "to look at")
if __name__ == "__main__": main(sys.argv[1])
