#!/usr/bin/env python3
"""run.py SERVER_DIR MODEL.gguf OUT.json [parts] [--budget N] [--threads N] [--lora F]: runs the parts of the evaluation (CRITERIA.md) on one model.
Every part uses the model's own chat template. Nothing here is specific to a model except whether its template can switch reasoning off."""
import argparse, json, math, pathlib, re, subprocess, sys, time, urllib.request, socket, os
here = pathlib.Path(__file__).parent
ap = argparse.ArgumentParser()
ap.add_argument("server"); ap.add_argument("model"); ap.add_argument("out"); ap.add_argument("parts", nargs="?", default="PXMGCN")
ap.add_argument("--budget", type=int, default=0); ap.add_argument("--threads", type=int, default=4); ap.add_argument("--lora"); ap.add_argument("--spans", action="store_true", help="X: every field must be a run of words of the message or a value of the draft, so nothing can be invented")
a = ap.parse_args()
with socket.socket() as s: s.bind(("127.0.0.1", 0)); port = s.getsockname()[1]
cmd = [a.server + "/llama-server", "-m", a.model, "--host", "127.0.0.1", "--port", str(port), "-np", "1", "-c", "4096" if "T" in a.parts else "2048", "-b", "128", "-ub", "128", "--no-repack", "-cram", "0", "-t", str(a.threads), "--jinja", "--no-webui"]
if a.lora: cmd += ["--lora", a.lora]
if a.budget: cmd += ["--reasoning-budget", str(a.budget)]
srv = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=open(a.out + ".log", "w"), env={**os.environ, "LD_LIBRARY_PATH": a.server})
def post(path, body):
    r = urllib.request.Request(f"http://127.0.0.1:{port}{path}", json.dumps(body).encode() if body is not None else None, {"Content-Type": "application/json"})
    return json.load(urllib.request.urlopen(r, timeout=600))
for _ in range(600):
    try:
        if post("/health", None)["status"] == "ok": break
    except Exception: time.sleep(0.2)
think = a.budget > 0
def chat(system, user, n, shots=(), schema=None, top=0):
    m = [{"role": "system", "content": system}]
    for u, v in shots: m += [{"role": "user", "content": u}, {"role": "assistant", "content": v}]
    b = {"messages": m + [{"role": "user", "content": user}], "temperature": 0, "max_tokens": n + a.budget, "cache_prompt": True, "chat_template_kwargs": {"enable_thinking": think}}
    if schema: b["response_format"] = {"type": "json_schema", "json_schema": {"name": "x", "strict": True, "schema": schema}}
    if top: b.update(logprobs=True, top_logprobs=top)
    t = time.time(); r = post("/v1/chat/completions", b); c = r["choices"][0]
    return c, time.time() - t, r["usage"]["completion_tokens"]
def sure(system, user, yes="yes", no="no"):
    c, _, _ = chat(system, user, 1, top=20)
    p = {yes: 1e-9, no: 1e-9}
    for t in c["logprobs"]["content"][0]["top_logprobs"]:
        w = t["token"].strip().lower()
        if w in p: p[w] += math.exp(t["logprob"])
    return math.log(p[yes] / p[no])
S = {"type": "string"}
def obj(**k): return {"type": "object", "properties": k, "required": list(k), "additionalProperties": False}
def measure(s): return obj(do={"enum": ["give", "take", "spend", "save", "forbid", "allow", "require", "limit", "take_over", "sell_off"]}, who=s, what=s, amount=s, paid_by=s, when=s, only_if=s, **{"except": s})
MEASURE = measure(S)
X_SYS = """You turn a message from the head of government into orders as JSON. Use the words of the message. Leave a field "" if the message says nothing about it. One entry for each measure.
kind: order; wish (a goal, but no measure); question; impossible (no government could do it).
do: give (money or things to who), take (a tax, duty, levy or payment from who), spend (on what), save (cut spending on what), forbid, allow, require (a duty of who), limit, take_over (into public hands), sell_off.
who: the people, firms or bodies it concerns. what: the thing or activity. amount: a sum, price, rate or number. paid_by: where the money comes from. when: start, end, duration. only_if: a condition. except: who or what is left out.
If there is a draft, return the whole draft as it stands after the message."""
E0 = dict(do="", who="", what="", amount="", paid_by="", when="", only_if="", **{"except": ""})
X_SHOTS = [("Message: Parents who adopt get 2,000 dollars at once, from the lottery fund, but not those who already have five children",
            json.dumps({"kind": "order", "measures": [{**E0, "do": "give", "who": "parents who adopt", "amount": "2,000 dollars", "paid_by": "the lottery fund", "when": "at once", "except": "those who already have five children"}]})),
           ('Draft: [{"do": "forbid", "who": "", "what": "plastic bags", "amount": "", "paid_by": "", "when": "from 2029", "only_if": "", "except": ""}]\nMessage: Markets may keep them, and pay shops for paper ones',
            json.dumps({"kind": "order", "measures": [{**E0, "do": "forbid", "what": "plastic bags", "when": "from 2029", "except": "markets"}, {**E0, "do": "give", "who": "shops", "what": "money for paper bags"}]}))]
N_SYS = """You follow talks between our government and another one. From our last message, give as JSON the kind of move and the terms on the table after it. we: what we give or do. they: what they give or do.
move: propose (new or changed terms), accept, refuse, argue (a reason, terms unchanged), threaten, ask, leave, greet. Keep terms that the message does not touch."""
N_SHOTS = [("Talks with Nepal. On the table: we: nothing. they: nothing.\nThey said: We are listening.\nWe say: We build your airport if your guides train our mountain rescue",
            json.dumps({"move": "propose", "we": ["build an airport for them"], "they": ["their guides train our mountain rescue"]})),
           ("Talks with Nepal. On the table: we: build an airport for them. they: their guides train our mountain rescue.\nThey said: We need it by 2028.\nWe say: 2029 at the earliest",
            json.dumps({"move": "propose", "we": ["build an airport for them by 2029"], "they": ["their guides train our mountain rescue"]}))]
res = {"model": a.model, "budget": a.budget, "lora": a.lora, "threads": a.threads}
def text(c): return c["message"].get("content") or ""
def load(f): return json.load(open(here / (f + ".json")))
try:
    if "P" in a.parts:
        rows = []
        for l in (here / "pairs.txt").read_text().splitlines():
            if l.startswith("#") or not l.strip(): continue
            k, ctx, msg, st = [x.strip() for x in l.split(" | ")]; t, f = [x.strip() for x in st.split(" || ")]
            q = ("" if ctx == "-" else "Context: " + ctx + "\n") + "Message from the head of government: " + msg + "\nStatement: %s\nIs the statement right?"
            sy = "You check statements about a message. Answer yes or no."
            rows.append([k, msg, t, round(sure(sy, q % t), 3), round(sure(sy, q % f), 3)])
        res["P"] = rows
    if "X" in a.parts:
        sch = obj(kind={"enum": ["order", "wish", "question", "impossible"]}, measures={"type": "array", "items": MEASURE, "maxItems": 4}); res["X"] = []
        for c in load("extract")["cases"]:
            u = ("Draft: " + json.dumps(c["draft"]) + "\n" if "draft" in c else "") + "Message: " + c["t"]
            if a.spans:
                w = c["t"].split(); sp = {""} | {" ".join(w[i:j]).strip(" .,;:") for i in range(len(w)) for j in range(i + 1, min(len(w), i + 14) + 1)} | {v for m in c.get("draft", []) for v in m.values()}
                sch = obj(kind={"enum": ["order", "wish", "question", "impossible"]}, measures={"type": "array", "items": measure({"enum": sorted(sp)}), "maxItems": 4})
            r, dt, n = chat(X_SYS, u, 420, X_SHOTS, sch); res["X"].append([c["t"], text(r), round(dt, 2), n])
    if "M" in a.parts:
        d = load("mechanism"); cs = list(d["conditions"]); sch = obj(condition={"enum": cs}, change={"enum": ["better", "worse"]}, loses={"enum": d["groups"] + ["nobody"]}); res["M"] = []
        sy = "A government takes a measure. Name as JSON the condition of the country it acts on most directly, whether that gets better or worse, and the group that loses most by it.\nConditions: " + "; ".join(cs) + ".\nGroups: " + "; ".join(d["groups"]) + "; nobody."
        for c in d["cases"]:
            r, dt, n = chat(sy, "Measure: " + c[0], 60, (), sch); res["M"].append([c[0], text(r), round(dt, 2), n])
    if "G" in a.parts:
        d = load("ground"); res["G"] = []
        for c in d["cases"]:
            r, dt, n = chat("Name the one category from the list that a phrase belongs to, as JSON.\nList: " + "; ".join(d[c[0]]) + ".", "Phrase: " + c[1], 30, (), obj(category={"enum": d[c[0]]})); res["G"].append([c[1], text(r), round(dt, 2), n])
    if "C" in a.parts:
        res["C"] = []
        sy = "The head of government gives an order. Say whether the civil service can carry it out as it stands, with sensible details of its own, or whether it is open who or what is meant. Answer yes (it is clear enough) or no (something has to be asked first)."
        for x, t, w in load("clarify")["cases"]:
            res["C"].append([t, w, round(sure(sy, ("" if x == "-" else "Context: " + x + "\n") + "Order: " + t + "\nIs it clear enough?"), 3)])
    if "N" in a.parts:
        L = {"type": "array", "items": S, "maxItems": 5}; res["N"] = []
        sch = obj(move={"enum": ["propose", "accept", "refuse", "argue", "threaten", "ask", "leave", "greet"]}, we=L, they=L)
        for c in load("negotiate")["cases"]:
            side = lambda s: "; ".join(t for w, t in c["table"] if w == s) or "nothing"
            u = f"Talks with {c['with']}. On the table: we: {side('we')}. they: {side('they')}.\nThey said: {c['said'] or 'We are listening.'}\nWe say: {c['t']}"
            r, dt, n = chat(N_SYS, u, 200, N_SHOTS, sch); res["N"].append([c["t"], text(r), round(dt, 2), n])
    if "T" in a.parts:   # part X again, asked the way models for tools are trained: every act is a tool, no examples, no form to learn
        acts = {"give": "Money or things go to somebody", "take": "Somebody has to pay a tax, duty, levy or price", "spend": "The state spends money on something", "save": "The state spends less on something", "forbid": "Something becomes forbidden", "allow": "Something becomes allowed",
                "require": "Somebody gets a duty", "limit": "A limit for a price, number or size", "take_over": "The state takes or buys something", "sell_off": "The state sells or hands over something it owns"}
        d = {"who": "the people, firms or bodies concerned", "what": "the thing or activity", "amount": "sum, price, rate or number", "paid_by": "where the money comes from", "when": "start, end, duration", "only_if": "a condition", "except": "who or what is left out"}
        tools = [{"type": "function", "function": {"name": k, "description": v, "parameters": {"type": "object", "properties": {p: {"type": "string", "description": q} for p, q in d.items()}, "required": ["what"]}}} for k, v in acts.items()]; res["X"] = []
        for c in load("extract")["cases"]:
            u = ("Draft so far: " + json.dumps([{k: v for k, v in m.items() if v} for m in c["draft"]]) + "\nChange to the draft: " if "draft" in c else "") + c["t"]
            sy = "You carry out the orders of the head of government with the tools. Use the words of the order and fill in only what it says. Several measures need several calls. For a change to a draft, call the tools for the whole draft as it is after the change. If the message is a question, a mere wish, or impossible, call no tool and say so."
            t = time.time(); r = post("/v1/chat/completions", {"messages": [{"role": "system", "content": sy}, {"role": "user", "content": u}], "tools": tools, "parallel_tool_calls": True, "temperature": 0, "max_tokens": 420 + a.budget, "chat_template_kwargs": {"enable_thinking": think}})
            m = r["choices"][0]["message"]; ms = []
            for x in m.get("tool_calls") or []:
                try: g = json.loads(x["function"]["arguments"])
                except Exception: g = {}
                ms.append({**E0, **{k: str(v) for k, v in g.items()}, "do": x["function"]["name"]})
            res["X"].append([c["t"], json.dumps({"kind": "order" if ms else c.get("kind", "none").split("|")[0], "measures": ms, "said": "" if ms else text(r["choices"][0])[:200]}), round(time.time() - t, 2), r["usage"]["completion_tokens"]])
    if "V" in a.parts:
        res["V"] = []
        sy = "You write one or two sentences that a person in a political game says. Use only the facts given. Keep numbers exactly as they are. Add no other facts, names, numbers or promises."
        for c in load("voice")["cases"]:
            r, dt, n = chat(sy, f"Speaker: {c['who']}\nSpeaks to: {c['to']}\nPosition: {c['view']}\nFacts:\n- " + "\n- ".join(c["facts"]) + "\nWhat does the speaker say?", 110); res["V"].append([c["who"], text(r), round(dt, 2), n])
finally:
    try: res["pss_mb"] = sum(int(l.split()[1]) for l in open(f"/proc/{srv.pid}/smaps_rollup") if l.startswith("Pss:")) // 1024
    except Exception: pass
    srv.kill()
json.dump(res, open(a.out, "w"), ensure_ascii=False, indent=0)
