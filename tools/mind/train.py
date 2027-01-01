"""Trains a small adapter (LoRA) for the language model: train.py BASE_DIR EXAMPLES.jsonl OUT_DIR [EPOCHS [CHECKPOINT_DIR STEP]]
BASE_DIR holds the original weights of Qwen3.5 0.8B. Only the adapter is trained and shipped, about 15 MB; the model itself stays as published.
Every 200 steps (or SAVE_EVERY, an even number) a complete checkpoint goes to OUT_DIR/STEP: the adapter in full precision (adapter_model.safetensors) and
state.pt with the optimizer, the random state, the step and the mean loss. The learning rate and the order of the examples follow from the step.
With CHECKPOINT_DIR and STEP a run goes on from there, exactly as if it had never stopped. Without state.pt (only the adapter was kept) the optimizer
starts afresh: close to the unbroken run, not the same.
Runs on a processor: about an hour on four cores for one pass. Needs torch, transformers and peft."""
import json, math, os, random, sys, time, torch
from transformers import AutoModelForCausalLM, AutoTokenizer
from peft import LoraConfig, get_peft_model, set_peft_model_state_dict
from safetensors.torch import load_file
base, data, out = sys.argv[1:4]; epochs = int(sys.argv[4]) if len(sys.argv) > 4 else 2
from_, first = (sys.argv[5], int(sys.argv[6])) if len(sys.argv) > 6 else ("", 0)
torch.manual_seed(1); rnd = random.Random(1); start = time.time()
tok = AutoTokenizer.from_pretrained(base)
model = AutoModelForCausalLM.from_pretrained(base, dtype=torch.bfloat16)
# The projections of the linear attention layers are rearranged when the model is converted for llama.cpp, so the adapter leaves them alone.
model = get_peft_model(model, LoraConfig(r=16, lora_alpha=32, lora_dropout=0.05, target_modules=["q_proj", "k_proj", "v_proj", "o_proj", "out_proj", "up_proj", "gate_proj", "down_proj"], task_type="CAUSAL_LM"))
params = [p for p in model.parameters() if p.requires_grad]
for p in params: p.data = p.data.float()
if from_:
    bad = set_peft_model_state_dict(model, load_file(from_ + "/adapter_model.safetensors")).unexpected_keys
    assert not bad, bad
model.print_trainable_parameters()
def encode(x):
    a = tok(f"<|im_start|>system\n{x['s']}<|im_end|>\n<|im_start|>user\n{x['u']}<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n", add_special_tokens=False).input_ids
    b = tok(x["a"] + "<|im_end|>", add_special_tokens=False).input_ids
    return a + b, ([-100] * len(a) + (b if x["task"] != "judge" else b[:1] + [-100] * (len(b) - 1)))
rows = [encode(json.loads(l)) for l in open(data)]
batches = []
for e in range(epochs):
  rnd.shuffle(rows)
  for i in range(0, len(rows), 512):   # of similar length, in random order
    here = []; part = sorted(rows[i:i + 512], key=lambda r: len(r[0])); cur = []
    for r in part:
        if cur and (len(cur) + 1) * len(r[0]) > 560: here.append(cur); cur = []
        cur.append(r)
    here.append(cur); rnd.shuffle(here); batches += here
total = len(batches); print(len(rows), "examples", total, "steps", flush=True)
import ctypes; give_back = ctypes.CDLL('libc.so.6').malloc_trim
opt = torch.optim.AdamW(params, lr=2e-4, weight_decay=0.0); mean = None
every = int(os.environ.get("SAVE_EVERY", 200)); assert every % 2 == 0
if from_ and os.path.exists(from_ + "/state.pt"):
    st = torch.load(from_ + "/state.pt"); assert st["step"] == first and st["total"] == total, "another run"
    opt.load_state_dict(st["optimizer"]); torch.set_rng_state(st["random"]); mean = st["mean"]
for n, b in enumerate(batches):
    if n < first: continue
    done = n / total
    for g in opt.param_groups: g["lr"] = 2e-4 * min(1, (n + 1) / 50) * (0.5 + 0.5 * math.cos(math.pi * done))
    L = max(len(r[0]) for r in b); ids = torch.full((len(b), L), tok.pad_token_id or 0); lab = torch.full((len(b), L), -100); mask = torch.zeros((len(b), L), dtype=torch.long)
    for i, (a, l) in enumerate(b): ids[i, :len(a)] = torch.tensor(a); lab[i, :len(l)] = torch.tensor(l); mask[i, :len(a)] = 1
    with torch.autocast("cpu", dtype=torch.bfloat16): h = model.base_model.model.model(input_ids=ids, attention_mask=mask, use_cache=False).last_hidden_state
    want = lab[:, 1:]; at = want != -100   # only the answers are worked out, which saves most of the time at the end
    with torch.autocast("cpu", dtype=torch.bfloat16): logits = model.base_model.model.lm_head(h[:, :-1][at])
    loss = torch.nn.functional.cross_entropy(logits.float(), want[at]); loss.backward()
    if n % 2 or n == total - 1: torch.nn.utils.clip_grad_norm_(params, 1.0); opt.step(); opt.zero_grad()   # two small batches at a time, which halves the memory
    mean = loss.item() if mean is None else 0.98 * mean + 0.02 * loss.item()
    if n % 20 == 0: print(f"{n} loss {mean:.3f} {(time.time() - start) / 60:.1f} min", flush=True)
    if n % 10 == 0: give_back(0)
    if n % every == every - 1:   # after an optimizer step: it goes on with step n + 1
        d = f"{out}/{n + 1}"; model.save_pretrained(d)
        torch.save({"step": n + 1, "total": total, "optimizer": opt.state_dict(), "random": torch.get_rng_state(), "mean": mean, "data": data, "epochs": epochs}, d + "/state.pt.part")
        os.replace(d + "/state.pt.part", d + "/state.pt")
model.save_pretrained(out); print("SAVED", flush=True)
