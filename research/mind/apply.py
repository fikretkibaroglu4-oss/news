#!/usr/bin/env python3
"""apply.py MODEL OUT.json dev|final: part L (tests/apply.py). The law stays in its own words; the engine asks about a case. Order of the three answers averaged out."""
import sys; from lib import *; import importlib.util as u
q = u.spec_from_file_location("at", pathlib.Path(__file__).parent / "tests/apply.py"); T = u.module_from_spec(q); q.loader.exec_module(T)
m = Mind(sys.argv[1]); O = ["yes", "no", "the law does not say"]; R = []; t0 = time.time()
for law, cs in (T.DEV if sys.argv[3] == "dev" else T.C):
    say = law[0] if len(law) == 1 else f"{law[0]}\nChanged later, in this order:\n" + "\n".join("- " + x for x in law[1:])
    for q, a in cs:
        p = m.pick("You apply a law to a case, as it is meant. Later changes count before earlier words.", f"Law: {say}\nCase: {q}", O); R.append([law[0][:40], q, a, "yns"[max(range(3), key=lambda i: p[i])], [round(x, 2) for x in p]])
ok = [r[2] == r[3] for r in R]; k = {x: f"{sum(o for o, r in zip(ok, R) if r[2] == x)}/{sum(r[2] == x for r in R)}" for x in "yns"}; yn = [(r[4][0] > r[4][1]) == (r[2] == "y") for r in R if r[2] != "s"]
print(sys.argv[1][:26], "apply", sys.argv[3], sum(ok), "of", len(R), k, "| yes/no only, where the law says something:", sum(yn), "of", len(yn), "| laws with all cases", sum(all(ok[i:i + 4]) for i in range(0, len(ok), 4)), "| sure above 0.9:", sum(o for o, r in zip(ok, R) if max(r[4]) > .9), "of", sum(max(r[4]) > .9 for r in R), "| %.1f s a question" % ((time.time() - t0) / len(R)), flush=True)
m.close(); o = json.load(open(sys.argv[2])) if pathlib.Path(sys.argv[2]).exists() else {}; o[sys.argv[3]] = R; json.dump(o, open(sys.argv[2], "w"), ensure_ascii=False, indent=0)
