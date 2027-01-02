#!/usr/bin/env python3
"""speed.py SERVER_DIR MODEL.gguf BUDGET CASES [--eval]: time per answer and highest memory (PSS, looked at every 0.1 s) with the settings the game starts its model with.
--eval leaves out the game's limits on stored checkpoints, as run.py did. Same prompt, examples and form as part X; cases evenly spread. Nothing else may run."""
import json, os, pathlib, re, subprocess, sys, threading, time, urllib.request
here = pathlib.Path(__file__).parent; d, model, budget, n = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
src = (here / "run.py").read_text(); ns = {"json": json}
exec(src[src.index('S = {"type": "string"}'):src.index('N_SYS = ')], ns)      # the very same prompt and form
sch = ns["obj"](kind={"enum": ["order", "wish", "question", "impossible"]}, measures={"type": "array", "items": ns["MEASURE"], "maxItems": 4})
cmd = [d + "/llama-server", "-m", model, "--host", "127.0.0.1", "--port", "18181", "-np", "1", "-c", "2048", "-b", "128", "-ub", "128", "--no-repack", "-cram", "0", "-t", "2", "--jinja", "--no-webui"]
if "--eval" not in sys.argv: cmd += ["-ctxcp", "3", "-cms", "256", "--poll", "0"]
if budget: cmd += ["--reasoning-budget", str(budget)]
srv = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, env={**os.environ, "LD_LIBRARY_PATH": d}); peak = 0
def watch():
    global peak
    while srv.poll() is None:
        try: peak = max(peak, int(re.search(r"Pss:\s+(\d+)", open(f"/proc/{srv.pid}/smaps_rollup").read()).group(1)) / 1024)
        except Exception: pass
        time.sleep(.1)
threading.Thread(target=watch, daemon=True).start()
def post(p, b): return json.load(urllib.request.urlopen(urllib.request.Request("http://127.0.0.1:18181" + p, json.dumps(b).encode() if b else None, {"Content-Type": "application/json"}), timeout=300))
try:
    for _ in range(600):
        try:
            if post("/health", None)["status"] == "ok": break
        except Exception: time.sleep(.1)
    cs = json.load(open(here / "extract.json"))["cases"]; cs = cs[::max(1, len(cs) // n)][:n]; ts = []; tk = []
    for c in cs:
        m = [{"role": "system", "content": ns["X_SYS"]}]
        for u, v in ns["X_SHOTS"]: m += [{"role": "user", "content": u}, {"role": "assistant", "content": v}]
        m.append({"role": "user", "content": ("Draft: " + json.dumps(c["draft"]) + "\n" if "draft" in c else "") + "Message: " + c["t"]})
        t = time.time(); r = post("/v1/chat/completions", {"messages": m, "temperature": 0, "max_tokens": 420 + budget, "cache_prompt": True, "chat_template_kwargs": {"enable_thinking": budget > 0}, "response_format": {"type": "json_schema", "json_schema": {"name": "x", "strict": True, "schema": sch}}})
        ts.append(time.time() - t); tk.append(r["usage"]["completion_tokens"])
finally: srv.kill()
w = sorted(ts[1:]); print("%-34s budget %3d %s first %.1f s, then median %.1f worst %.1f s, tokens median %d, peak %d MB" % (pathlib.Path(model).stem, budget, "eval" if "--eval" in sys.argv else "game", ts[0], w[len(w) // 2], w[-1], sorted(tk)[len(tk) // 2], peak), flush=True)
