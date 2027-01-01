#!/usr/bin/env python3
"""Does a model understand a message, whatever form its answers have? For each pair of statements in game/tests/strange.txt, one true and the same with
its meaning turned around, asks: is this right? It counts a pair when the true one is found more likely than the false one. Half are found by chance.
  pairs.py PORT [SCALE]     llama-server on PORT; SCALE 1 with our training, 0 for the model as it was published"""
import json, math, pathlib, sys, urllib.request

port, scale = sys.argv[1], float(sys.argv[2]) if len(sys.argv) > 2 else 1.0

def sure(message, statement):
    p = ("<|im_start|>system\nIs the statement about the message right? Answer Yes or No.<|im_end|>\n<|im_start|>user\nMessage: %s\nStatement: %s<|im_end|>\n"
         "<|im_start|>assistant\n<think>\n\n</think>\n\n") % (message, statement)
    b = {"prompt": p, "n_predict": 1, "temperature": 0, "n_probs": 20, "cache_prompt": True, "lora": [{"id": 0, "scale": scale}]}
    r = urllib.request.Request("http://127.0.0.1:%s/completion" % port, json.dumps(b).encode(), {"Content-Type": "application/json"})
    top = json.load(urllib.request.urlopen(r))["completion_probabilities"][0]["top_logprobs"]
    yes = sum(math.exp(t["logprob"]) for t in top if t["token"].strip().lower() == "yes")
    no = sum(math.exp(t["logprob"]) for t in top if t["token"].strip().lower() == "no")
    return math.log((yes + 1e-9) / (no + 1e-9))

message, right, both, n = "", 0, 0, 0
for l in (pathlib.Path(__file__).parents[2] / "game/tests/strange.txt").read_text().split("\n"):
    if l[:4] in ("law ", "talk", "even"): message = " ".join(l.split(" | ")[1:])
    if not l.startswith("? "): continue
    true, false = l[2:].split(" || ")
    a, b = sure(message, true), sure(message, false)
    n += 1; right += a > b; both += a > 0 > b
    if a <= b: print("turned around: %s  (%.1f, %.1f)  %s" % (true, a, b, message[:60]))
print("%d of %d pairs told apart; %d with both answers right" % (right, n, both))
