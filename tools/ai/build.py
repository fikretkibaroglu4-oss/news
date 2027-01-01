#!/usr/bin/env python3
"""Trains the small network that reads written decisions: phrases.txt -> game/data/reader.bin and reader_words.txt.

A large sentence model, all-MiniLM-L6-v2 (Apache 2.0), is the teacher. It learns the subjects from phrases.txt, then labels some 90,000 sentences made
from a wide vocabulary. A network small enough for the game learns to give the same answers. Only that small network ships: it needs no internet,
no library and no graphics card, and reads a sentence in a few milliseconds.

    curl -O https://chroma-onnx-models.s3.amazonaws.com/all-MiniLM-L6-v2/onnx.tar.gz     (unpack it)
    pip install numpy scipy scikit-learn onnxruntime
    python3 -I tools/ai/build.py <unpacked folder with model.onnx and vocab.txt> <folder for the labelled sentences>
"""
import random, re, struct, sys, time, unicodedata
from pathlib import Path
import numpy as np
import scipy.sparse as sp
from sklearn.decomposition import PCA
from sklearn.linear_model import LogisticRegression

HERE = Path(__file__).resolve().parent
GAME = HERE.parent.parent / "game"
MODEL, CACHE = Path(sys.argv[1]), Path(sys.argv[2])
DIMS, HIDDEN, LONGEST = 96, 128, 40
random.seed(7); rng = np.random.default_rng(7)

vocab = [l.rstrip("\n") for l in open(MODEL / "vocab.txt", encoding="utf8")]
ids = {w: i for i, w in enumerate(vocab)}


def pieces(text: str) -> list:
    """Whole words where the vocabulary has them, else the longest parts it knows. reader.gd does the same."""
    text = "".join(c for c in unicodedata.normalize("NFD", text.lower()) if unicodedata.category(c) != "Mn")
    out = []
    for w in re.findall(r"[a-z]+", text):
        i, got = 0, []
        while i < len(w):
            j = len(w)
            while j > i and ("##" if i else "") + w[i:j] not in ids: j -= 1
            if j == i: got = []; break
            got.append(ids[("##" if i else "") + w[i:j]]); i = j
        out += got
    return out[:LONGEST]


def teacher(sentences: list) -> np.ndarray:
    import onnxruntime as ort
    o = ort.SessionOptions(); o.intra_op_num_threads = 4
    s = ort.InferenceSession(str(MODEL / "model.onnx"), o)
    order = sorted(range(len(sentences)), key=lambda i: len(sentences[i]))
    out = np.zeros((len(sentences), 384), np.float32)
    for i in range(0, len(order), 256):
        part = order[i:i + 256]
        rows = [[101] + sentences[j] + [102] for j in part]
        n = max(map(len, rows))
        x = np.array([r + [0] * (n - len(r)) for r in rows]); m = np.array([[1] * len(r) + [0] * (n - len(r)) for r in rows])
        h = s.run(None, {"input_ids": x, "attention_mask": m, "token_type_ids": np.zeros_like(x)})[0]
        v = (h * m[..., None]).sum(1)
        out[part] = v / np.linalg.norm(v, axis=1, keepdims=True)
    return out


texts, labels = [], []
for line in (HERE / "phrases.txt").read_text().splitlines():
    if line.strip() and not line.startswith("#"):
        name, rest = line.split(": ", 1)
        for p in rest.split("|"): texts.append(p.strip()); labels.append(name)
classes = sorted(set(labels))

if not (CACHE / "labelled.npz").exists():
    t0 = time.time()
    x = teacher([pieces(t) for t in texts])
    judge = LogisticRegression(C=5.0, max_iter=2000).fit(x, labels)
    whole = [w for w in vocab if w.isascii() and w.isalpha() and len(w) > 2]
    near = teacher([[ids[w]] for w in whole])
    verbs = "raise increase cut reduce ban allow build fund end stop support protect give buy sell limit expand close open help tax subsidise hire fire free scrap introduce abolish improve make keep start double send invest in".split(" ")
    people = "children farmers women students workers companies the poor cities soldiers patients drivers tourists the elderly families teachers everyone foreigners criminals".split(" ")
    frames = ["{v} {w}", "{v} the {w}", "more {w}", "{v} {w} for {p}", "less {w}", "{v} {w} and {u}", "we should {v} {w}", "{v} {u} {w}"]
    made = []
    for w in whole:
        for f in random.sample(frames, 2): made.append(f.format(v=random.choice(verbs), w=w, u=random.choice(whole), p=random.choice(people)))
        made.append(w)
    at = {w: i for i, w in enumerate(whole)}
    wraps = ["{}", "we should {}", "i want to {}", "{} immediately", "{} next year", "{} across the country", "{} by ten percent", "please {}", "{} for everyone", "{} to save money", "the government must {}", "pass a law to {}"]
    for t in texts:
        parts = t.split()
        for _ in range(42):
            q = list(parts)
            for k in range(len(q)):
                r = random.random()
                if r < 0.28 and q[k] in at:
                    close = np.argpartition(-(near @ near[at[q[k]]]), 12)[:12]
                    q[k] = whole[random.choice(list(close))]
                elif r < 0.36 and len(q) > 2: q[k] = ""
            made.append(random.choice(wraps).format(" ".join(w for w in q if w)))
    made = [pieces(t) for t in made]
    made = [m for m in made if m]
    p = judge.predict_proba(teacher(made)).astype(np.float32)
    flat = np.concatenate([np.array(m) for m in made]); ends = np.cumsum([len(m) for m in made])
    first = PCA(DIMS, random_state=0).fit_transform(teacher([[i] for i in range(len(vocab))]))
    np.savez(CACHE / "labelled.npz", flat=flat, ends=ends, p=p[:, [list(judge.classes_).index(c) for c in classes]], first=first, teach=judge.predict_proba(x))
    print("%d sentences labelled in %.0f s" % (len(made), time.time() - t0)); sys.exit()

# --- The small network: mean of word-piece vectors, one hidden layer, one output for each subject ---
d = np.load(CACHE / "labelled.npz")
made = np.split(d["flat"], d["ends"][:-1]); target = d["p"]
mine = [pieces(t) for t in texts]
sharp = np.eye(len(classes), dtype=np.float32)[[classes.index(l) for l in labels]]


def bag(rows: list) -> sp.csr_matrix:
    n = np.array([max(1, len(r)) for r in rows])
    return sp.csr_matrix((np.repeat(1.0 / np.sqrt(n), [len(r) for r in rows]).astype(np.float32), (np.repeat(np.arange(len(rows)), [len(r) for r in rows]), np.concatenate([np.asarray(r, int) for r in rows if len(r)]))), (len(rows), len(vocab)))


x = sp.vstack([bag(made)] + [bag(mine)] * 12).tocsr()
t = np.vstack([target ** 1.6 / (target ** 1.6).sum(1, keepdims=True)] + [sharp] * 12)
e = (d["first"] / d["first"].std() * 0.5).astype(np.float32)
a = rng.normal(0, 1 / np.sqrt(DIMS), (DIMS, HIDDEN)).astype(np.float32); ab = np.zeros(HIDDEN, np.float32)
b = rng.normal(0, 1 / np.sqrt(HIDDEN), (HIDDEN, len(classes))).astype(np.float32); bb = np.zeros(len(classes), np.float32)
params = [e, a, ab, b, bb]; m1 = [np.zeros_like(p) for p in params]; m2 = [np.zeros_like(p) for p in params]


def run(x, drop=0.0):
    h0 = x @ e
    h1 = np.maximum(0, h0 @ a + ab)
    keep = (rng.random(h1.shape) > drop) / (1 - drop) if drop else 1.0
    h1 = h1 * keep
    z = h1 @ b + bb
    z = np.exp(z - z.max(1, keepdims=True))
    return h0, h1, z / z.sum(1, keepdims=True), keep


step, rounds, size, t0 = 0, 14, 256, time.time()
for epoch in range(rounds):
    order = rng.permutation(x.shape[0]); rate = 0.0025 * (1 - epoch / rounds) ** 1.0
    for i in range(0, len(order), size):
        part = order[i:i + size]; xb = x[part]; step += 1
        h0, h1, y, keep = run(xb, 0.2)
        g = (y - t[part]) / len(part)
        gh = (g @ b.T) * (h1 > 0) * keep
        g0 = gh @ a.T
        rows = np.unique(xb.indices)
        ge = (xb.T @ g0)[rows]
        for k, (p, gr) in enumerate(zip(params, [ge, h0.T @ gh, gh.sum(0), h1.T @ g, g.sum(0)])):
            sel = rows if k == 0 else slice(None)
            m1[k][sel] = 0.9 * m1[k][sel] + 0.1 * gr; m2[k][sel] = 0.999 * m2[k][sel] + 0.001 * gr * gr
            p[sel] -= (rate * m1[k][sel] / (1 - 0.9 ** step) / (np.sqrt(m2[k][sel] / (1 - 0.999 ** step)) + 1e-8)).astype(np.float32)

scale = np.percentile(np.abs(e), 99.9)   # one byte a number, as the game will read it
q = np.clip(np.round(e / scale * 127), -127, 127).astype(np.int8); e = q.astype(np.float32) * scale / 127
keep_rows = [i for i, w in enumerate(vocab) if re.fullmatch(r"(##)?[a-z]+", w)]
COUNTRIES = {"kenya", "japan", "poland", "haiti", "russia", "iran", "belgium", "belarus", "cuba", "ukraine", "africa", "france", "canada", "estonia", "nepal", "syria", "norway", "chinese"}
right = [0, 0]; total = [0, 0]; batch = 0
for line in (GAME / "tests/decisions.txt").read_text().splitlines():
    if line.startswith("# Second"): batch = 1
    if line.startswith("#") or " => " not in line: continue
    said, want = line.split(" => ")
    y = run(bag([pieces(" ".join("them" if w.lower() in COUNTRIES else w for w in said.split()))]))[2][0]
    top = np.argsort(-y)[:3]; good = classes[top[0]] == want.split()[0]
    right[batch] += good; total[batch] += 1
    if not good: print("  %-62s %-18s read as %s" % (said, want, ", ".join("%s %.2f" % (classes[i], y[i]) for i in top)))
print("first batch %d of %d, second batch %d of %d, %.0f s" % (right[0], total[0], right[1], total[1], time.time() - t0))
(GAME / "data/reader_words.txt").write_text("\n".join(vocab[i] for i in keep_rows) + "\n\n" + "\n".join(classes))
with open(GAME / "data/reader.bin", "wb") as f:
    f.write(struct.pack("<4If", len(keep_rows), DIMS, HIDDEN, len(classes), scale / 127))
    for p in (a, ab, b, bb): f.write(p.astype("<f4").tobytes())
    f.write(q[keep_rows].tobytes())
