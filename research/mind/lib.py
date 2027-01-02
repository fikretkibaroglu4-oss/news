"""One llama-server, asked through the model's own chat template. Settings as the game would use them."""
import json, math, os, socket, subprocess, time, urllib.request, re, sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent / "tests"))
W = pathlib.Path(os.environ.get("MIND_WORK", "/tmp/claude-0/s/497993141440/scratchpad")); BIN = W / "bin/llama"
class Mind:
    def __init__(s, model, threads=4, ctx=4096, extra=(), prefix=()):
        BIN = W / ("bin/llama2" if os.environ.get("MIND_NEW") else os.environ.get("MIND_BIN", "bin/llama"))
        with socket.socket() as k: k.bind(("127.0.0.1", 0)); s.port = k.getsockname()[1]
        s.model = str(model); s.calls = []
        m = model if os.path.exists(str(model)) else W / "models" / model
        s.p = subprocess.Popen([*prefix, str(BIN / "llama-server"), "-m", str(m), "--host", "127.0.0.1", "--port", str(s.port), "-np", "1", "-c", str(ctx), "-b", "256", "-ub", "256", "-cram", "0", "-t", str(threads), "--jinja", "--no-webui", *extra],
            stdout=subprocess.DEVNULL, stderr=open(W / f"server-{s.port}.log", "w"), env={**os.environ, "LD_LIBRARY_PATH": str(BIN)})
        for _ in range(900):
            try:
                if s.post("/health", None)["status"] == "ok": break
            except Exception:
                if s.p.poll() is not None: raise SystemExit("server died: " + open(W / f"server-{s.port}.log").read()[-800:])
                time.sleep(.2)
    def post(s, path, body):
        r = urllib.request.Request(f"http://127.0.0.1:{s.port}{path}", json.dumps(body).encode() if body is not None else None, {"Content-Type": "application/json"})
        return json.load(urllib.request.urlopen(r, timeout=1800))
    def chat(s, system, user, n=300, shots=(), schema=None, top=0, think=0, temp=0, seed=1, grammar=None):
        m = [{"role": "system", "content": system}] if system else []
        for u, v in shots: m += [{"role": "user", "content": u}, {"role": "assistant", "content": v}]
        b = {"messages": m + [{"role": "user", "content": user}], "temperature": temp, "seed": seed, "max_tokens": n + think, "cache_prompt": True, "chat_template_kwargs": {"enable_thinking": think > 0}}
        if think: b["thinking_budget_tokens"] = think
        if schema: b["response_format"] = {"type": "json_schema", "json_schema": {"name": "x", "strict": True, "schema": schema}}
        if grammar: b["grammar"] = grammar
        if top: b.update(logprobs=True, top_logprobs=top)
        t = time.time(); r = s.post("/v1/chat/completions", b); c = r["choices"][0]; s.calls.append([round(time.time() - t, 2), r["usage"]["prompt_tokens"], r["usage"]["completion_tokens"]])
        s.last = c; return c["message"].get("content") or ""
    def pick(s, system, user, options, turns=None, think=0):
        """Probability of each option. Every option stands once in every place (or `turns` of them) and the logs are averaged, so that place counts for nothing."""
        if os.environ.get("MIND_NEW"):
            a, _, b = user.rpartition("\n"); return s.decide(a, system + " " + b.replace("Question: ", ""), options)
        k = len(options); L = "ABCDEFGHIJKLMNOP"; tot = [0.0] * k; ts = turns or k
        for r in range(ts):
            o = [(i + r) % k for i in range(k)]
            q = user + "\n" + "\n".join(f"{L[j]}) {options[i]}" for j, i in enumerate(o)) + "\nAnswer with the letter only."
            s.chat(system, q, 1, top=20); p = {}
            for t in s.last["logprobs"]["content"][0]["top_logprobs"]:
                w = t["token"].strip()
                if w in L[:k]: p[w] = p.get(w, 0) + math.exp(t["logprob"])
            z = sum(p.values()) + 1e-9
            for j, i in enumerate(o): tot[i] += math.log((p.get(L[j], 0) + 1e-6) / z) / ts
        m = max(tot); e = [math.exp(x - m) for x in tot]; return [x / sum(e) for x in e]
    def decide(s, state, question, options):
        """A decision model (llama.cpp b13377 or newer, /v1/systemone): a chance for each option in one pass, no text. Asked in two orders and averaged."""
        k = len(options); tot = [0.0] * k
        for o in (list(range(k)), list(range(k))[::-1]):
            t = time.time(); r = s.post("/v1/systemone", {"state": state, "questions": {"q": {"type": "choice", "instructions": question, "criteria": {f"o{i}": options[i] for i in o}}}}); s.calls.append([round(time.time() - t, 2), 0, 0])
            s.raw = r; p = s.probs(r); 
            for i in range(k): tot[i] += math.log(p.get(f"o{i}", 0) + 1e-6) / 2
        m = max(tot); e = [math.exp(x - m) for x in tot]; return [x / sum(e) for x in e]
    def probs(s, r):
        def find(x):
            if isinstance(x, dict):
                if "o0" in x and isinstance(x["o0"], (int, float)): return x
                for v in x.values():
                    y = find(v)
                    if y: return y
            if isinstance(x, list):
                if x and isinstance(x[0], dict) and any(str(v).startswith("o") for v in x[0].values()):
                    K = next(k for k, v in x[0].items() if str(v).startswith("o")); P = next(k for k, v in x[0].items() if isinstance(v, (int, float))); return {a[K]: a[P] for a in x}
                for v in x:
                    y = find(v)
                    if y: return y
        return find(r) or {}
    def pss(s): return sum(int(l.split()[1]) for l in open(f"/proc/{s.p.pid}/smaps_rollup") if l.startswith("Pss:")) // 1024
    def close(s): s.p.kill(); s.p.wait()
def js(t):
    try: return json.loads(t)
    except Exception:
        m = re.search(r"\{.*\}", t, re.S)
        try: return json.loads(m.group(0)) if m else None
        except Exception: return None

def framed(c):
    """The message with what the engine knows about it: who speaks to whom, so that "you" and "we" have names. Used when FRAME is set; plain otherwise."""
    if c[1] != "talks": return (c[2] + "\n" if c[2] else "") + "The head of government: " + c[3]
    if not os.environ.get("FRAME"): return c[2] + "\nWe say: " + c[3]
    w = re.match(r"Talks with (\w+)", c[2])[1]
    return re.sub(r"\bthey: ", f"{w}: ", re.sub(r"\bThey said: ", f"{w} said: ", c[2])) + f"\nOur message to {w} (in it, \"you\" and \"your\" mean {w}; \"I\", \"we\" and \"our\" mean us): " + c[3]
