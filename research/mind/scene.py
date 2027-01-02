#!/usr/bin/env python3
"""scene.py MODEL OUT.json [server options]: whole scenes with the real new core (read only copy), game settings, two threads. Times and memory as a player would have them.
1 The player writes. 2 Model: words -> laws in the core's shape (ground.py, the mode frozen in the report). 3 Engine: reads the law back in a plain sentence, tries it out over four years, names what changed. 4 Engine picks the minister who loses most and the strongest true facts against. 5 Model: words the objection. 6 The player answers; the model ties the answer to one of the true facts or to none; the engine alone decides what that is worth (rival.py).
What the core cannot carry out keeps its words; the model proposes links to known conditions (sign only), and answers a case.
Written out in full for the reader: nothing here is a score."""
import sys, threading; sys.argv, A = [sys.argv[0]], sys.argv; from ground import *; import plan
S = [("IND", "India", "Everybody over 60 in the villages gets 15 dollars a month, and cigarettes get 40 percent dearer", "The old people have nobody left at home who feeds them, the young are all in the cities."),
     ("BRA", "Brazil", "Take a tenth from the police and give the hospitals a tenth more", "Half the murders happen because people are poor, not because a policeman is missing."),
     ("NGA", "Nigeria", "Nobody washes in the rivers we drink from any more, whoever does it sweeps the market for a week", "")]
MIN = {"debt": "the minister of finance", "balance": "the minister of finance", "homicides": "the minister of the interior", "attendance": "the minister of education", "child_deaths": "the minister of health", "adult_deaths": "the minister of health", "unemployment": "the minister of labour", "poverty": "the minister of social affairs", "inflation": "the head of the central bank"}
SAY = {"debt": "government debt", "balance": "the yearly balance of the budget", "homicides": "murders", "attendance": "years children spend at school", "child_deaths": "children who die before five", "adult_deaths": "adults who die before sixty", "unemployment": "people without work", "poverty": "people in extreme poverty", "inflation": "prices", "output": "what the country produces"}
BAD = {"debt": 1, "balance": -1, "homicides": 1, "attendance": -1, "child_deaths": 1, "adult_deaths": 1, "unemployment": 1, "poverty": 1, "inflation": 1, "output": -1}
m = Mind(A[1], threads=2, ctx=4096, extra=A[3:]); peak = [0]; go = True; out = []
def watch():
    while go: peak[0] = max(peak[0], m.pss()); time.sleep(.2)
threading.Thread(target=watch, daemon=True).start()
for c, name, msg, reply in S:
    r = {"country": name, "player": msg}; t = time.time(); x = js(m.chat(SY, "Decision: " + msg, 260, SHOT, ALL)); L = []; r["first"] = x["laws"]
    for l in x["laws"]: L += [l] if l["act"] == "not possible here" else exact(m, msg, l)[0]
    r["laws"] = L; r["s_reading"] = round(time.time() - t, 1); K = [to_core(l) for l in L if l["act"] != "not possible here"]
    if K:
        a = plan.ask_core([{"country": c, "months": 48, "variants": [K]}])[0]; r["ms_engine"] = round(a["ms"]); D = a["results"][0]; r["answers"] = D["answers"]; F = []
        for y in D["changed"]:
            k = y["figure"]
            if k not in SAY: continue
            d = y["with"] - y["without"]; rel = d / (abs(y["without"]) or 1); F.append([k, rel * BAD[k] if k not in ("balance", "debt") else d * BAD[k] / 100, f"{SAY[k]}: {'up' if d > 0 else 'down'} by {abs(d if k in ('debt', 'balance') else 100 * rel):.1f}{' points of output' if k in ('debt', 'balance') else ' percent'} after four years"])
        F.sort(key=lambda f: -f[1]); r["facts"] = F; W2 = [f for f in F if f[1] > 0][:2]; G = [f for f in F if f[1] < 0][-2:]
        if W2:
            t = time.time(); who = MIN.get(W2[0][0], "the prime minister"); r["minister"] = who
            r["objection"] = m.chat("You are a minister speaking to your head of government in a cabinet meeting. Say in one or two sentences what you think of the decision, to the point, in your own manner. Use only the facts given; invent no numbers, names or events.", f"You are: {who}\nDecision: {msg}\nYou are against it, because:\n- " + "\n- ".join(f[2] for f in W2), 90); r["s_objection"] = round(time.time() - t, 1)
            t = time.time(); O = [f[2] for f in W2 + G] + ["something that is not in this list"]; p = m.pick("You follow a debate. Say which fact the speaker's answer is about.", f"Decision: {msg}\nThe minister objected.\nThe head of government answers: {reply}\nWhich fact is it about?", O); r["reply"] = reply; r["tied_to"] = [[o, round(v, 2)] for o, v in zip(O, p)]; r["s_tie"] = round(time.time() - t, 1)
    else:
        t = time.time(); r["links"] = []
        for k, w in (("child_deaths", "children who die before five"), ("homicides", "murders"), ("attendance", "years children spend at school"), ("unemployment", "people without work")):
            p, q = (m.pick("You know how countries work. Choose the most likely effect within a few years, all else being equal.", f"In a country there is {v} of this than before: washing in rivers that people drink from.\nWhat happens to this: {w}?", ["it rises", "it falls", "it hardly changes"]) for v in ("more", "less"))
            j = [p[0] * q[1], p[1] * q[0], p[2] * q[2]]; r["links"].append([w, ["+", "-", "0"][max(range(3), key=lambda i: j[i])], [round(v, 2) for v in j]])
        r["s_links"] = round(time.time() - t, 1); t = time.time(); r["case"] = []
        for q in ("A woman washes clothes in the river that gives the village its drinking water. Is that allowed?", "A boy swims in the sea. Does this law forbid it?", "A man washed in the river people drink from. Must he sweep the market?", "Must the village build a well?"): p = m.pick("You apply a law to a case, as it is meant. Later changes count before earlier words.", f"Law: {msg}\nCase: {q}", ["yes", "no", "the law does not say"]); r["case"].append([q, ["yes", "no", "not said"][max(range(3), key=lambda i: p[i])]])
        r["s_cases"] = round(time.time() - t, 1)
    out.append(r); print(json.dumps(r, ensure_ascii=False, indent=1), flush=True)
go = False; print("highest memory of the model process (PSS, MB)", peak[0]); m.close(); json.dump({"model": A[1], "options": A[3:], "peak_mb": peak[0], "scenes": out}, open(A[2], "w"), ensure_ascii=False, indent=0)
