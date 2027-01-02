#!/usr/bin/env python3
"""mechrun.py MODEL OUT.json dev|final: part E (tests/mech.py). Three ways to ask for the same knowledge.
direct   law -> does the condition rise, fall or hardly change?
link     the kind of law already says whether there will be more or less of the activity (the engine's business, not asked). The model is asked only for the neutral link: with MORE of it, does the condition rise, fall, hardly change?
twoway   the same link asked both ways round (more / less) and joined, so that a liking for "rises" or for bad news cancels
link and twoway get the activity in words, as a perfect reading would supply it: an upper bound for that step."""
import sys; from lib import *; import mech
m = Mind(sys.argv[1]); D = mech.DEV if sys.argv[3] == "dev" else mech.C; O = ["it rises", "it falls", "it hardly changes"]
SY = "You know how countries work. Choose the most likely effect within a few years, all else being equal."
V = [1, -1, 0]; R = []; best = lambda p: V[max(range(3), key=lambda i: p[i])]
for act, more, less, cond, up in D:
    a, b = (m.pick(SY, f"A new law: {x}.\nWhat happens to this: {cond}?", O) for x in (more, less))
    p, q = (m.pick(SY, f"In a country there is {w} of this than before: {act}.\nWhat happens to this: {cond}?", O) for w in ("more", "less"))
    j = [p[0] * q[1], p[1] * q[0], p[2] * q[2]]
    R.append([act, up, [best(a), best(b)], best(p), best(j), [[round(x, 2) for x in y] for y in (a, b, p, q)]])
n = len(R); print(sys.argv[1][:26], sys.argv[3], "direct pairs", sum(r[2] == [r[1], -r[1]] for r in R), "| link", sum(r[3] == r[1] for r in R), "| twoway", sum(r[4] == r[1] for r in R), "of", n, "| direct single", sum((r[2][0] == r[1]) + (r[2][1] == -r[1]) for r in R), "of", 2 * n, flush=True)
m.close(); o = json.load(open(sys.argv[2])) if pathlib.Path(sys.argv[2]).exists() else {}; o[sys.argv[3]] = R; json.dump(o, open(sys.argv[2], "w"))
