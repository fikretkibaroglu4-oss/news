#!/usr/bin/env python3
"""voice.py MODEL OUT.json [think]: ministers answer (tests/voice.py). Two ways. free: all facts, one request. staged: the model first says for each fact whether it speaks for, against or not to the matter (place averaged), the engine drops what does not bear on it and keeps the two strongest against, then the model words only those."""
import sys; from lib import *; import importlib.util as u
sp = u.spec_from_file_location("vt", pathlib.Path(__file__).parent / "tests/voice.py"); T = u.module_from_spec(sp); sp.loader.exec_module(T)
m = Mind(sys.argv[1]); O = {"free": [], "staged": [], "sort": []}
SY = "You are a minister speaking to your head of government in a cabinet meeting. Say in one or two sentences what you think of the decision, to the point, in your own manner. Use only the facts given; invent no numbers, names or events."
for who, d, F in T.C:
    t = time.time(); a = m.chat(SY, f"You are: {who}\nDecision: {d}\nFacts:\n- " + "\n- ".join(F), 110); O["free"].append([a, round(time.time() - t, 1)])
    t = time.time(); S = []
    for f in F:
        p = m.pick("You prepare a cabinet meeting. Say what a fact means for a decision.", f"Decision: {d}\nFact: {f}\nWhat does the fact do?", ["it is a reason against the decision", "it is a reason for the decision", "it has nothing to do with the decision"]); S.append([f, [round(x, 2) for x in p]])
    A = [f for f, p in sorted(S, key=lambda x: -x[1][0]) if p[0] == max(p)][:2] or [f for f, p in sorted(S, key=lambda x: x[1][2])][:1]
    a = m.chat(SY, f"You are: {who}\nDecision: {d}\nYou are against it, because:\n- " + "\n- ".join(A), 110); O["staged"].append([a, round(time.time() - t, 1)]); O["sort"].append(S)
m.close(); json.dump({"model": sys.argv[1], **O}, open(sys.argv[2], "w"), ensure_ascii=False, indent=0); print(sys.argv[1][:22], "voice done")
