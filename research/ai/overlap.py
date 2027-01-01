#!/usr/bin/env python3
"""overlap.py AI_BRANCH_CHECKOUT: largest word overlap (Jaccard, words over 3 letters) of any message here with any line of the locked test, the diagnostic set and the training data. Prints numbers only."""
import json, pathlib, re, sys
h = pathlib.Path(__file__).parent; w = pathlib.Path(sys.argv[1])
W = lambda t: frozenset(x for x in re.findall(r"[a-z]+", t.lower()) if len(x) > 3)
mine = [l.split(" | ")[2] for l in (h / "pairs.txt").read_text().splitlines() if l and l[0] != "#"]
mine += [c["t"] for f in ("extract", "negotiate") for c in json.load(open(h / (f + ".json")))["cases"]] + [c[0] for c in json.load(open(h / "mechanism.json"))["cases"]] + [c[1] for c in json.load(open(h / "clarify.json"))["cases"]]
for f in ("game/tests/ideas.txt", "game/tests/strange.txt", "tools/mind/runs/ad2/train.jsonl"):
    L = [W(l) for l in (w / f).read_text().splitlines()]; L = [x for x in L if len(x) > 2]
    s = sorted((max(len(W(m) & x) / len(W(m) | x) for x in L) for m in mine if len(W(m)) > 2), reverse=True)
    print(f, "largest", ["%.2f" % x for x in s[:5]], "of", len(s))
