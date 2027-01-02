#!/usr/bin/env python3
"""selfcheck.py SERVER_DIR MODEL READINGS.json OUT.json: shows a model each reading as a plain sentence, made by rules from the fields, beside the message, and asks whether it says the same.
Tests the idea that the model can catch its own wrong readings. Any model can check any other's readings."""
import json, math, subprocess, sys, time, urllib.request, os, socket
import score_lib as sl
V = {"give": "{who} receive {amount} {what}", "take": "{who} have to pay {amount} {what}", "spend": "the state spends {amount} on {what} {who}", "save": "the state spends less on {what} {who}", "forbid": "{who} are forbidden: {what}", "allow": "{who} are allowed: {what}", "require": "{who} have the duty: {what} {amount}", "limit": "a limit for {what} {who}: {amount}", "take_over": "the state takes over {what}", "sell_off": "the state sells {what} {who} {amount}"}
def say(m):
    s = V[m["do"]].format(**{k: m.get(k, "") for k in ("who", "what", "amount")})
    for k, t in (("paid_by", "; paid by "), ("when", "; time: "), ("only_if", "; only if: "), ("except", "; except: ")): s += t + m[k] if m.get(k) else ""
    return " ".join(s.split())
d, model, src, out = sys.argv[1:5]
with socket.socket() as s: s.bind(("127.0.0.1", 0)); port = s.getsockname()[1]
srv = subprocess.Popen([d + "/llama-server", "-m", model, "--host", "127.0.0.1", "--port", str(port), "-np", "1", "-c", "2048", "-t", "2", "--no-repack", "--jinja", "--no-webui"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, env={**os.environ, "LD_LIBRARY_PATH": d})
def post(p, b): return json.load(urllib.request.urlopen(urllib.request.Request(f"http://127.0.0.1:{port}{p}", json.dumps(b).encode() if b else None, {"Content-Type": "application/json"}), timeout=300))
for _ in range(400):
    try:
        if post("/health", None)["status"] == "ok": break
    except Exception: time.sleep(.2)
rows = []; V2 = json.load(open(sl.here / "results/verdicts.json"))   # hand verdicts overrule the checks
for c, x in zip(sl.X, json.load(open(src))["X"]):
    o = sl.js(x[1])
    if "kind" in c or not o or not o.get("measures"): continue
    r = ". ".join(say(m) for m in o["measures"]); dr = "Law before: " + ". ".join(say(m) for m in c["draft"]) + "\n" if "draft" in c else ""
    b = {"messages": [{"role": "system", "content": "You compare a written order with what an official has understood. Answer yes if nothing is wrong, missing or swapped. Otherwise answer no."}, {"role": "user", "content": f"{dr}Order: {c['t']}\nUnderstood: {r}\nRight and complete?"}], "temperature": 0, "max_tokens": 1, "logprobs": True, "top_logprobs": 20, "chat_template_kwargs": {"enable_thinking": False}}
    p = {"yes": 1e-9, "no": 1e-9}
    for t in post("/v1/chat/completions", b)["choices"][0]["logprobs"]["content"][0]["top_logprobs"]:
        w = t["token"].strip().lower()
        if w in p: p[w] += math.exp(t["logprob"])
    rows.append([sl.key("X", x[0], x[1]), bool(V2.get(sl.key("X", x[0], x[1]), sl.xok(c, o))), round(math.log(p["yes"] / p["no"]), 2), r])
srv.kill(); json.dump(rows, open(out, "w"), indent=0)
g = [x[2] for x in rows if x[1]]; w = [x[2] for x in rows if not x[1]]
print("right %d wrong %d auc %.2f (0.5 = no use)" % (len(g), len(w), sum((a > b) + .5 * (a == b) for a in g for b in w) / max(1, len(g) * len(w))))
