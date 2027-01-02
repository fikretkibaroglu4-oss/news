"""rules.py: the baseline without any model. Plain English grammar by pattern: modal words, conditions, exceptions, times, sums, both sides of a deal. Written against the spent messages of research/ai and dev.py, not against final.py."""
import re
COND = r"\b(unless|only if|if|when(?:ever)?|once|as long as|provided(?: that)?|except(?: for| those)?|but not|until|within|from|starting|paid by|for)\b"
def tail(s):
    """Takes conditions, exceptions, times and sums out of a clause."""
    f = {}
    for k, p in (("except", r",?\s*\b(?:except(?: for| those)?|but not|excepted:?|unless)\b\s+([^,;.]+)"), ("if", r",?\s*\b(?:only if|if|provided(?: that)?|as long as|once)\b\s+([^,;.]+)"), ("paid_by", r",?\s*\b(?:paid (?:by|from)|financed by)\b\s+([^,;.]+)"),
                 ("when", r",?\s*\b((?:until|within|from|after|before|by|for)\s+(?:the )?(?:\d{4}|\w+ (?:days?|weeks?|months?|years?|hours?)|next \w+|\w+ o'clock))")):
        m = re.search(p, s, re.I)
        if m: f[k] = m[1].strip(); s = s[:m.start()] + s[m.end():]
    m = re.search(r"\b(?:\d[\d,.]*|half|a (?:third|quarter|tenth)|twice|double|\w+) ?(?:%|percent|dollars?|euros?|cents?|million|billion)?(?: (?:a|per|each|an) \w+)?", s) if re.search(r"\d|dollar|euro|percent|half|third|quarter", s) else None
    if m and re.search(r"\d|half|third|quarter|tenth", m[0]): f["amount"] = m[0].strip()
    return s.strip(" ,."), f
def law(t):
    out = []
    for s in re.split(r"(?<=[.!?;])\s+|, and (?=\w+ (?:\w+ )?(?:must|may|pay|get|have))", t):
        s = s.strip(" .!"); 
        if not s: continue
        s, f = tail(s)
        for p, mode in ((r"^(?:no|nobody|no one|none)\b(.*?)\b(?:may|must|can|has to|have to|shall|gets?|should)\b(.*)", "must_not"), (r"^(.*?)\b(?:must not|may not|cannot|can't|may no longer|shall not)\b(.*)", "must_not"), (r"^(.*?)\b(?:don't|doesn't|do not|does not|no longer) (?:have to|pay|need)\b(.*)", "need_not"),
                        (r"^(.*?)\b(?:must|have to|has to|shall|needs? to|are to|is to)\b(.*)", "must"), (r"^(.*?)\b(?:may|can|are allowed to)\b(.*)", "may"), (r"^(.*?)\b(?:pays?)\b(.*)", "must"), (r"^(.*?)\b(?:gets?|receives?|earns?)\b(.*)", "state_does")):
            m = re.match(p, s, re.I)
            if m:
                w, d = m[1].strip() or "anyone", m[2].strip()
                if "pays?" in p: d = "pay " + d
                if mode == "state_does": out.append({"who": "the government", "mode": mode, "does": "give " + d, "to": w, **f})
                else:
                    c = {"who": w, "mode": mode, "does": d, **f}; r = re.search(r"\bto (?!\w+ )(.*)|\bto ((?:the|each|every|their|its) .*)", d)
                    if r: c["to"] = (r[1] or r[2]).strip()
                    out.append(c)
                break
        else:
            m = re.match(r"(?:please )?(let|give|pay|stop|end|forbid|ban|close|cut|abolish|scrap|free|no more|no|tax|put|turn|build|make|raise|lower|double|halve|\w+)\b(.*)", s, re.I)
            v, d = m[1].lower(), m[2].strip(); mode = "state_stops" if v in ("stop", "end", "cut", "abolish", "scrap") else "must_not" if v in ("forbid", "ban", "no more", "no") else "state_does"
            if v == "let" and " " in d: a = re.match(r"((?:the |all |every )?\S+)(.*)", d); out.append({"who": a[1], "mode": "may", "does": a[2].strip(), **f})
            else: out.append({"who": "anyone" if mode == "must_not" else "the government", "mode": mode, "does": (d if mode == "must_not" else v + " " + d), **f})
    return {"clauses": out[:4]}
def talk(ctx, t):
    old = [{"who": w, "does": d.strip()} for w, d in re.findall(r"\b(we|they): (.*?)(?=\. (?:they|They)|$|\. )", ctx)]; old = [x for x in old if x["does"] != "nothing"]
    low = t.lower(); mv = "accept" if re.search(r"\b(deal|agreed|accept|we sign)\b", low) else "refuse" if re.search(r"^no\b|can't|cannot|won't|never", low) else "reason" if re.search(r"\bbecause\b|remember", low) else "threat" if re.search(r"\bor else\b|if .* (?:close|stop|end)s?\b", low) else "question" if t.strip().endswith("?") else "offer"
    new = []
    for p in re.split(r"[,;.]| and in return | if | for (?=our|your|us|you)", t):
        a = re.search(r"\b(your|you(?:'ll)?|us)\b", p, re.I); b = re.search(r"\b(we(?:'ll)?|our|i)\b", p, re.I)
        if a or b: new.append({"who": "we" if b and (not a or b.start() < a.start()) else "they", "does": p.strip()})
    if mv != "offer": new = []
    n = re.findall(r"\b\d+\b", t)
    if n and old and not new and mv == "offer":
        for x in old:
            if re.search(r"\d", x["does"]): x["does"] = re.sub(r"\d[\d,.]*", n[0], x["does"], count=1); break
    return {"move": mv, "clauses": old + new}
def read(c):
    if c[1] == "talks": return talk(c[2], c[3])
    if c[1] == "revision":
        o = law(re.sub(r"Draft:|\d\. ", "", c[2])); _, f = tail(c[3]); [o["clauses"][0].update(f)]; o["clauses"][0].setdefault("except", c[3]); return o
    return law(c[3])
if __name__ == "__main__":
    import sys, json; from lib import *; import dev, final; from read import back
    for p, M in (("dev", dev), ("final", final)):
        R = {c[0]: [read(c), 0, 0] for c in M.C}
        if p == "dev": [print(c[3][:70], "=>", back(R[c[0]][0])) for c in M.C]
        O = json.load(open("results/r-rules.json")) if (pathlib.Path("results/r-rules.json")).exists() else {"model": "rules"}; O[p + "/rules"] = R; json.dump(O, open("results/r-rules.json", "w"), ensure_ascii=False, indent=0)
