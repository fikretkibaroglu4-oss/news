#!/usr/bin/env python3
"""slots.py RESULT.json ... | slots.py --qa MODEL_DIR OUT.json: five things an order may say, asked one by one, on the 26 fresh orders of extract.json. Gold below, written before any run.
A reading model of another kind (a small encoder that marks the answer in the sentence, or says there is none) against the generating models on the same gold.
Right: the field holds the words that belong there, or is empty where the message says nothing. Counted apart: found (gold present), silent (gold absent). Bar as in CRITERIA.md: found >= 90%, silent >= 90%."""
import json, re, sys
import score_lib as sl
# payer, amount, when (start, end, season, hours), condition, except; "" = the message says nothing
GOLD = [("landlord", "rent", "", "", ""), ("school", "cost price", "", "", ""), ("jet", "300", "", "", ""), ("", "", "2032", "", "island"), ("", "", "", "clean|river", ""), ("", "", "", "", ""), ("", "20", "", "", ""),
        ("parade", "doubl", "dry season", "", ""), ("", "200", "sunday", "", ""), ("", "two", "first grade", "", ""), ("", "", "", "", ""), ("", "tenth", "", "", "rose"), ("", "5 cent", "", "less|2024", ""), ("", "", "", "", "van"),
        ("", "day", "", "book", ""), ("whoever|paint", "one euro", "", "paint", ""), ("", "twice", "2030", "", ""), ("", "", "ten|six", "", ""), ("", "", "", "foster|two", ""), ("cruise", "ton", "", "", ""), ("", "once a year", "", "", ""),
        ("bank", "", "", "close", ""), ("", "", "", "", ""), ("", "half", "", "", ""), ("", "15", "", "", ""), ("", "", "", "", "")]
Q = ["Who has to pay?", "How much or how many?", "When does it apply, start or end?", "On what condition?", "Who or what is exempt?"]
NAMES = ["payer", "amount", "when", "condition", "except"]; B = [c for c in sl.X if "want" in c and "draft" not in c]; assert len(B) == len(GOLD)
def count(rows):
    f = [[0, 0] for _ in Q]; s = [0, 0]
    for g, r in zip(GOLD, rows):
        for i in range(5):
            if g[i]: f[i][1] += 1; f[i][0] += bool(re.search(g[i], r[i], re.I))
            else: s[1] += 1; s[0] += not r[i].strip()
    return " ".join("%s %d/%d" % (n, *x) for n, x in zip(NAMES, f)) + " | found %.0f%% silent %.0f%%" % (100 * sum(x[0] for x in f) / sum(x[1] for x in f), 100 * s[0] / s[1])
def of(o):
    ms = (o or {}).get("measures", []); j = lambda k: " ".join(m.get(k, "") for m in ms).strip()
    return [(j("paid_by") + " " + " ".join(m["who"] for m in ms if m["do"] == "take")).strip(), j("amount"), j("when"), j("only_if"), j("except")]
if __name__ == "__main__":
    if sys.argv[1] == "--qa":
        import time, torch
        from transformers import AutoTokenizer, AutoModelForQuestionAnswering
        torch.set_num_threads(2); t = AutoTokenizer.from_pretrained(sys.argv[2]); m = AutoModelForQuestionAnswering.from_pretrained(sys.argv[2]).eval(); rows = []; at = time.time()
        for c in B:
            r = []
            for q in Q:
                x = t(q, c["t"], return_tensors="pt", return_offsets_mapping=True); off = x.pop("offset_mapping")[0].tolist(); ids = x.sequence_ids(0) if hasattr(x, "sequence_ids") else None
                with torch.no_grad(): o = m(**x)
                s, e = o.start_logits[0], o.end_logits[0]; none = (s[0] + e[0]).item(); best = (-1e9, 0, 0)
                for i in range(len(off)):
                    if ids[i] != 1: continue
                    for j in range(i, min(len(off), i + 15)):
                        if ids[j] == 1 and (s[i] + e[j]).item() > best[0]: best = ((s[i] + e[j]).item(), i, j)
                r.append(c["t"][off[best[1]][0]:off[best[2]][1]] if best[0] > none else "")
            rows.append(r)
        print("%s: %s, %.2f s a message" % (sys.argv[2].rstrip("/").split("/")[-1], count(rows), (time.time() - at) / len(B))); json.dump(rows, open(sys.argv[3], "w"), indent=0)
    else:
        for f in sys.argv[1:]:
            R = {x[0]: x[1] for x in json.load(open(f)).get("X", [])}; print("%-22s %s" % (f.split("/")[-1][:-5], count([of(sl.js(R[c["t"]])) for c in B])))
