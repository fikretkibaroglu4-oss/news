"""Trains a small adapter (LoRA) for the language model: train.py BASE_DIR EXAMPLES.jsonl OUT_DIR [HOURS]
BASE_DIR holds the original weights of Qwen3.5 0.8B. Only the adapter is trained and shipped, about 11 MB; the model itself stays as published.
Runs on a processor: two to three hours on four cores. Needs torch, transformers and peft."""
import json, math, random, sys, time, torch
from transformers import AutoModelForCausalLM, AutoTokenizer
from peft import LoraConfig, get_peft_model
base, data, out = sys.argv[1:4]; limit = float(sys.argv[4]) * 3600 if len(sys.argv) > 4 else 1e9
torch.manual_seed(1); rnd = random.Random(1); start = time.time()
tok = AutoTokenizer.from_pretrained(base)
model = AutoModelForCausalLM.from_pretrained(base, dtype=torch.bfloat16)
# The projections of the linear attention layers are rearranged when the model is converted for llama.cpp, so the adapter leaves them alone.
model = get_peft_model(model, LoraConfig(r=8, lora_alpha=16, target_modules=["q_proj", "k_proj", "v_proj", "o_proj", "out_proj", "up_proj", "gate_proj", "down_proj"], task_type="CAUSAL_LM"))
params = [p for p in model.parameters() if p.requires_grad]
for p in params: p.data = p.data.float()
model.print_trainable_parameters()
def encode(x):
    a = tok(f"<|im_start|>system\n{x['s']}<|im_end|>\n<|im_start|>user\n{x['u']}<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n", add_special_tokens=False).input_ids
    b = tok(x["a"] + "<|im_end|>", add_special_tokens=False).input_ids
    return a + b, ([-100] * len(a) + (b if x["task"] != "judge" else b[:1] + [-100] * (len(b) - 1)))
rows = [encode(json.loads(l)) for l in open(data)]
rnd.shuffle(rows); batches = []
for i in range(0, len(rows), 512):   # of similar length, in random order
    part = sorted(rows[i:i + 512], key=lambda r: len(r[0])); cur = []
    for r in part:
        if cur and (len(cur) + 1) * len(r[0]) > 1100: batches.append(cur); cur = []
        cur.append(r)
    batches.append(cur)
rnd.shuffle(batches); total = len(batches); print(len(rows), "examples", total, "steps", flush=True)
opt = torch.optim.AdamW(params, lr=2e-4, weight_decay=0.0); mean = None
for n, b in enumerate(batches):
    used = time.time() - start; done = max(n / total, used / limit)
    if done >= 1: break
    for g in opt.param_groups: g["lr"] = 2e-4 * min(1, (n + 1) / 50) * (0.5 + 0.5 * math.cos(math.pi * done))
    L = max(len(r[0]) for r in b); ids = torch.full((len(b), L), tok.pad_token_id or 0); lab = torch.full((len(b), L), -100); mask = torch.zeros((len(b), L), dtype=torch.long)
    for i, (a, l) in enumerate(b): ids[i, :len(a)] = torch.tensor(a); lab[i, :len(l)] = torch.tensor(l); mask[i, :len(a)] = 1
    with torch.autocast("cpu", dtype=torch.bfloat16): h = model.base_model.model.model(input_ids=ids, attention_mask=mask, use_cache=False).last_hidden_state
    want = lab[:, 1:]; at = want != -100   # only the answers are worked out, which saves most of the time at the end
    with torch.autocast("cpu", dtype=torch.bfloat16): logits = model.base_model.model.lm_head(h[:, :-1][at])
    loss = torch.nn.functional.cross_entropy(logits.float(), want[at]); loss.backward()
    torch.nn.utils.clip_grad_norm_(params, 1.0); opt.step(); opt.zero_grad()
    mean = loss.item() if mean is None else 0.98 * mean + 0.02 * loss.item()
    if n % 20 == 0: print(f"{n} loss {mean:.3f} {(time.time() - start) / 60:.1f} min", flush=True)
    if n and n % 200 == 0: model.save_pretrained(out)
model.save_pretrained(out); print("SAVED", flush=True)
