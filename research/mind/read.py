#!/usr/bin/env python3
"""read.py MODEL OUT.json dev|final MODE...: part R of CRITERIA.md. Message -> meaning the engine could use. MODES
old    the form of the earlier study, its prompt word for word
new    clauses that keep the order of a natural sentence: who, must/may/..., does what, to whom; empty fields may be left out
two    first said again in plain full sentences (free text), then the new form
best   four more readings by chance (temperature 0.8); the model then says which restated version means the same as the message, place averaged out
fix    new form, then plain checks by rule (a number, a condition word or a whole sentence of the message has no counterpart; both sides of a deal): if one complains, the model sees its own reading and the complaint and writes again, once
words  no form. The law stays a plain sentence that the player reads; drafts and talks are edited part by part: for each part on the table the engine asks whether it stays, changes or goes, has only the changed part written again, then asks whether something new is given, by us or by them
think  new form after reasoning, budget N tokens (think384, think1024 ...)
Nothing here mentions or derives from a case in final.py."""
import sys, json, time, re
from lib import *
import dev, final
S = {"type": "string"}
MODE = ["must", "may", "must_not", "need_not", "state_does", "state_stops"]
def obj(req, **k): return {"type": "object", "properties": k, "required": req, "additionalProperties": False}
OPT = dict(to=S, amount=S, paid_by=S, when=S, **{"if": S, "except": S})
LAW = obj(["clauses"], clauses={"type": "array", "minItems": 1, "maxItems": 4, "items": obj(["who", "mode", "does"], who=S, mode={"enum": MODE}, does=S, **OPT)})
TALK = obj(["move", "clauses"], move={"enum": ["offer", "accept", "refuse", "reason", "threat", "question", "gift"]}, reason=S, clauses={"type": "array", "maxItems": 5, "items": obj(["who", "does"], who={"enum": ["we", "they"]}, does=S, **OPT)})
LAW_SYS = """You write down what the head of government has decided, as clauses in JSON. Write in English, in plain words, only what the message says or clearly means.
who: who acts, pays or is bound. mode: must (gets a duty), may (gets a right), must_not (is forbidden), need_not (an old duty or ban ends), state_does (the government itself gives, pays, builds, does), state_stops (the government itself ends something).
does: what, with its object. to: who receives it. amount: sum, price, share or number. paid_by: where the money comes from. when: time or duration. if: condition. except: who or what is left out.
Leave out fields that do not apply. One clause for each separate measure. If there is a draft, write the whole draft as it stands after the message."""
LAW_SHOTS = [("The head of government: Parents who adopt get 2,000 dollars at once, from the lottery fund, but not those who already have five children",
   '{"clauses": [{"who": "the government", "mode": "state_does", "does": "pay money", "to": "parents who adopt a child", "amount": "2,000 dollars each", "paid_by": "the lottery fund", "when": "at once", "except": "parents who already have five children"}]}'),
  ("Draft: 1. Shops may not hand out plastic bags from 2029.\nThe head of government: markets can keep them. and a shop thats caught pays 500 to the beach cleaners",
   '{"clauses": [{"who": "shops", "mode": "must_not", "does": "hand out plastic bags", "when": "from 2029", "except": "markets"}, {"who": "shops that still hand out plastic bags", "mode": "must", "does": "pay a fine", "to": "the people who clean the beaches", "amount": "500"}]}')]
TALK_SYS = """You keep the record of talks between our government (we) and another one (they). Write down in JSON where things stand after our last message, in English and plain words.
move: what our message does: offer (new or changed terms), accept, refuse, reason (an argument, terms unchanged), threat, question, gift (we give and want nothing).
reason: the argument our message gives, if any. clauses: every term on the table after our message. who: the side that gives or does it. does: what. to, amount, paid_by, when, if, except: only if they apply.
Keep terms that our message does not touch. Leave out terms that were dropped."""
TALK_SHOTS = [("Talks with Nepal. On the table: nothing. They said: We are listening.\nWe say: We build your airport if your guides train our mountain rescue",
   '{"move": "offer", "clauses": [{"who": "we", "does": "build an airport for them"}, {"who": "they", "does": "let their guides train our mountain rescue"}]}'),
  ("Talks with Nepal. On the table: we: an airport. they: their guides train our mountain rescue. They said: We need it by 2028.\nWe say: 2029 at the earliest, concrete has to dry",
   '{"move": "offer", "reason": "concrete needs time to dry", "clauses": [{"who": "we", "does": "build an airport for them", "when": "2029 at the earliest"}, {"who": "they", "does": "let their guides train our mountain rescue"}]}')]
PLAIN = "Say again in plain, complete English sentences what is decided. Name in every sentence who does or pays, what, and to whom. Keep every condition, number, time and exception. Say each thing once. Add nothing."
# the form of the earlier study, unchanged
o = open(pathlib.Path(__file__).parent.parent / "ai/run.py").read(); g = {"json": json}; exec(o[o.index('S = {"type"'):o.index("res = {")], g)
OLD_KIND = g["obj"](kind={"enum": ["order", "wish", "question", "impossible"]}, measures={"type": "array", "items": g["MEASURE"], "maxItems": 4})
OLD_N = g["obj"](move={"enum": ["propose", "accept", "refuse", "argue", "threaten", "ask", "leave", "greet"]}, we={"type": "array", "items": S, "maxItems": 5}, they={"type": "array", "items": S, "maxItems": 5})
def back(r, talk=False):
    """The reading as a sentence, by rule."""
    if not r: return "(nothing)"
    M = {"must": "must", "may": "may", "must_not": "must not", "need_not": "no longer have to / are no longer forbidden to", "state_does": "[the state]", "state_stops": "[the state stops]"}
    L = []
    for c in r.get("clauses", []):
        s = f"{c.get('who', '')} {M.get(c.get('mode'), '')} {c.get('does', '')}".replace("  ", " ")
        for k, w in (("to", "to"), ("amount", "amount"), ("paid_by", "paid by"), ("when", "when"), ("if", "if"), ("except", "except")):
            if c.get(k): s += f"; {w}: {c[k]}"
        L.append(s)
    return (f"[{r['move']}]" + (f" because {r['reason']}" if r.get("reason") else "") + " " if "move" in r else "") + " | ".join(L)
def setup(kind): return (TALK_SYS, TALK_SHOTS, TALK) if kind == "talks" else (LAW_SYS, LAW_SHOTS, LAW)
def user(c): return framed(c)
def read(m, c, mode):
    sy, sh, sc = setup(c[1]); u = user(c); n0 = len(m.calls)
    if mode == "old":
        if c[1] == "talks":
            a = re.match(r"Talks with (\w+)\. On the table: (.*?)\. They said: (.*)", c[2]); tb = a[2]; we = re.search(r"we: (.*?)(?=\. they:|$)", tb); th = re.search(r"they: (.*)", tb)
            return js(m.chat(g["N_SYS"], f"Talks with {a[1]}. On the table: we: {we[1] if we else 'nothing'}. they: {th[1] if th else 'nothing'}.\nThey said: {a[3]}\nWe say: {c[3]}", 250, g["N_SHOTS"], OLD_N))
        return js(m.chat(g["X_SYS"], (c[2] + "\n" if c[2] else "") + "Message: " + c[3], 420, g["X_SHOTS"], OLD_KIND))
    if mode == "new": return js(m.chat(sy, u, 350, sh, sc))
    if mode == "two":
        p = m.chat(PLAIN + (" These are talks: say what we give or do and what they give or do, all terms as they stand after our message, and what our message is (offer, acceptance, refusal, reason, threat, question, gift)." if c[1] == "talks" else " If there is a draft, say the whole draft as it stands after the message."), u, 220)
        r = js(m.chat(sy, u + "\nIn other words: " + p.strip().replace("\n", " "), 350, sh, sc))
        if r: r["plain"] = p
        return r
    if mode == "best":
        R = [js(m.chat(sy, u, 350, sh, sc))] + [js(m.chat(sy, u, 350, sh, sc, temp=.8, seed=i)) for i in range(4)]; T = {}
        for r in R:
            if r: T.setdefault(back(r), [r, 0])[1] += 1
        if len(T) == 1: r = list(T.values())[0][0]; r["sure"] = 1.0; return r
        p = m.pick("You check the record of what a head of government said. Choose the version that means exactly what was said: same people, same roles, nothing lost, nothing added.", u, list(T))
        b = max(range(len(T)), key=lambda i: p[i]); r = list(T.values())[b][0]; r["sure"] = round(p[b], 2); r["others"] = [x for x in T if x != back(r)]; return r
    if mode == "fix":
        r = js(m.chat(sy, u, 350, sh, sc)); w = lint(c, r)
        if not w: return r
        q = js(m.chat(sy, u + "\nA first record was: " + json.dumps({k: v for k, v in (r or {}).items()}, ensure_ascii=False) + "\nChecked by hand: " + "; ".join(w) + ".\nWrite the whole record again, right this time.", 350, sh, sc))
        if q: q["complaint"] = w; q["first"] = back(r)
        return q or r
    if mode == "words": return words(m, c, u)
    if mode.startswith("think"): return js(m.chat(sy, u, 400, sh, sc, think=int(mode[5:])))
def words(m, c, u):
    G = "You keep the record of a government. Go only by what was said."; ask = lambda q, o: (lambda p: max(range(len(o)), key=lambda i: p[i]))(m.pick(G, u + "\n" + q, o)); w = lambda q, n=70: m.chat(G + " Answer with one short, complete sentence in English, in plain words, nothing else.", u + "\n" + q, n).strip().split("\n")[0]
    if c[1] == "talks":
        tb = re.search(r"On the table: (.*?)\. They said:", c[2])[1]; they = re.match(r"Talks with (\w+)", c[2])[1]; out = []
        mv = ["offer", "accept", "refuse", "reason", "threat", "question", "gift"]; say = ["it offers or changes terms", "it accepts what is on the table", "it refuses", "it gives an argument, the terms stay", "it threatens", "it asks something", "it gives something and wants nothing for it"]; k = mv[ask("What does our letter do?", say)]
        items = [(s, x.strip()) for s, x in re.findall(r"(we|they): (.*?)(?=\. they:|\. we:|$)", tb) if x.strip() and x.strip() != "nothing"]
        for s, x in items:
            name = "our side gives" if s == "we" else f"{they} gives"; z = ask(f"On the table is: {name}: {x}. What becomes of this part after our letter?", ["it stays as it is", "it stays, but amount, time or condition changes", "it is dropped"])
            if z == 0: out.append({"who": s, "does": x})
            if z == 1: out.append({"who": s, "does": w(f"On the table was: {name}: {x}. Say this part as it stands after our letter.")})
        for s, a in (("we", "our side"), ("they", they)):
            old = " besides what is already on the table" if items else ""
            if ask(f"Does our letter name something new that {a} shall give or do{old}?", ["yes", "no"]) == 0: out.append({"who": s, "does": w(f"What new thing shall {a} give or do according to our letter? Begin with \"{'We' if s == 'we' else they}\".")})
        return {"move": k, "clauses": out}
    parts = [x.strip() for x in re.split(r"\d+\. ", re.sub(r"^Draft: ?", "", c[2])) if x.strip()] if c[2] else []; out = []
    for x in parts:
        z = ask(f"Part of the draft: \"{x}\" What becomes of this part after the message?", ["it stays as it is", "it is changed or limited", "it is dropped"])
        if z == 0: out.append({"does": x})
        if z == 1: out.append({"does": w(f"Part of the draft: \"{x}\" Write this part anew, as it stands after the message, with everything that still holds.")})
    if parts:
        if ask("Does the message add a rule that changes none of the parts of the draft but stands beside them?", ["yes", "no"]) == 0: out.append({"does": w("Write only the new rule.")})
        return {"clauses": out}
    return {"clauses": [{"does": x} for x in m.chat(PLAIN + " One or two sentences are enough. Do not write \"the head of government decides\".", u, 160).strip().split("\n") if x.strip()][:4]}
NUM = {"one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "twelve": 12, "fifteen": 15, "half": .5, "halve": .5, "double": 2, "triple": 3, "third": 3, "quarter": 4, "twice": 2, "fifth": 5}
def nums(t): return {float(x.replace(",", "")) for x in re.findall(r"\d[\d,]*(?:\.\d+)?", t) if x.strip(",")} | {float(v) for k, v in NUM.items() if re.search(rf"\b{k}\b", t, re.I)}
def lint(c, r):
    """Complaints any engine could make without understanding. Not a judgement of meaning."""
    if not r: return ["nothing was written"]
    t, b = c[3], back(r); w = []
    lost = nums(t) - nums(b + " " + b.replace("-", " "))
    if lost and not re.search(r"double|triple|halve|half|fifth|third|quarter", t, re.I): w.append("these numbers of the message are missing: " + ", ".join(f"{x:g}" for x in sorted(lost)))
    for p, k in ((r"\b(unless|except|but not|other than)\b", "except"), (r"\b(only if|as long as|provided|only when)\b", "if")):
        if re.search(p, t, re.I) and not any(x.get(k) or x.get("if") for x in r.get("clauses", [])): w.append(f"the message has a condition or an exception ('{re.search(p, t, re.I)[0]}'), the record has none")
    if c[1] != "talks":
        for x in r.get("clauses", []):
            if x.get("mode", "").startswith("state") and re.search(r"\bpay|give|fund", x.get("does", "")) and not x.get("to"): w.append("somebody is paid or given something, but it is not said who (field to)")
            if x.get("who") and x.get("to") and x["who"].lower() == x["to"].lower(): w.append("the same people give and receive")
    return w
if __name__ == "__main__":
    model, out, part = sys.argv[1:4]; m = Mind(model); cases = {"dev": dev, "final": final}[part].C
    try: O = json.load(open(out))
    except Exception: O = {"model": model}
    for mode in sys.argv[4:]:
        t0 = time.time(); R = {}
        for c in cases:
            n0 = len(m.calls); t = time.time(); r = read(m, c, mode); R[c[0]] = [r, round(time.time() - t, 1), sum(x[2] for x in m.calls[n0:])]
        O[part + "/" + mode + ("+names" if os.environ.get("FRAME") else "")] = R; json.dump(O, open(out, "w"), ensure_ascii=False, indent=0)
        print(model[:24], part, mode, "valid", sum(bool(v[0]) for v in R.values()), "%.0f s" % (time.time() - t0), flush=True)
    m.close()
