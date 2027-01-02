#!/usr/bin/env python3
"""ctxrun.py MODEL OUT.json context|context2 [think N]: does the country count, or only what is usual? Three ways from the same answers.
plain   the chance of each answer, given the country
minus   the same, with the habit taken away: log chance with the country minus log chance for a country of which nothing is known (weight 1, fixed beforehand, never tuned)
think   N tokens of reasoning, then a letter; one order only
Bar, before the run: 90% of pairs for use without the engine; `minus` counts as a real help if it gains at least 4 pairs over both sets and loses none to speak of."""
import sys; from lib import *; import importlib
T = importlib.import_module(sys.argv[3]).K; th = int(sys.argv[5]) if len(sys.argv) > 5 else 0; m = Mind(sys.argv[1], ctx=4096); R = []; top = lambda p: max(range(len(p)), key=lambda i: p[i]); t0 = time.time()
SY = "You advise a head of government. Judge by the situation of this country, not by what is usual elsewhere."
for d, q, o, a, b in T:
    u = lambda f: f"Country: {f}\nDecision: {d}\nQuestion: {q}"; n = m.pick(SY, u("nothing is known about it."), o); row = [d, [], [], [], n]
    for f, r in (a, b):
        p = m.pick(SY, u(f), o); row[1].append(top(p) == r); row[2].append(top([math.log(x + 1e-4) - math.log(y + 1e-4) for x, y in zip(p, n)]) == r); row[3].append([round(x, 3) for x in p])
        if th:
            s = m.chat(SY, u(f) + "\n" + "\n".join(f"{'ABCD'[i]}) {x}" for i, x in enumerate(o)) + "\nAnswer with the letter only.", 6, think=th); g = re.search(r"[ABCD]", s); row.append(bool(g) and "ABCD".index(g[0]) == r)
    R.append(row)
c = lambda k: f"{sum(all(r[k]) for r in R)} pairs, {sum(sum(r[k]) for r in R)} single"
print(sys.argv[1][:26], sys.argv[3], "of", len(R), "| plain", c(1), "| minus", c(2), ("| think %d: %d pairs, %d single" % (th, sum(r[5] and r[6] for r in R), sum(r[5] + r[6] for r in R))) if th else "", "%.0f s" % (time.time() - t0), flush=True)
m.close(); O = json.load(open(sys.argv[2])) if pathlib.Path(sys.argv[2]).exists() else {}; O[sys.argv[3] + (f"/think{th}" if th else "")] = R; json.dump(O, open(sys.argv[2], "w"), ensure_ascii=False, indent=0)
