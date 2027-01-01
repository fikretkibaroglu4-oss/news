#!/usr/bin/env python3
"""Trains the network that understands what the player writes: phrases.txt, asks.txt and the texts of the game -> game/data/reader.bin and reader_words.txt.

A large sentence model, all-MiniLM-L6-v2 (Apache 2.0), is the teacher. It learns the subjects from phrases.txt, then labels some 300,000 sentences made
from a wide vocabulary. A network small enough for the game learns four things from them at once:
  subject   which of the matters a government can act on
  kind      an order, or a question, and which sort of question (asks.txt)
  way       more or less of it, for verbs the rules do not list
  meaning   128 numbers, close together for texts that mean the same. With them the game compares any two texts: an answer with the options of a
            request, a question with the decisions taken before.
Only that small network ships: it needs no internet, no library and no graphics card, and reads a sentence in a few milliseconds.

    curl -O https://chroma-onnx-models.s3.amazonaws.com/all-MiniLM-L6-v2/onnx.tar.gz     (unpack it)
    pip install numpy scipy scikit-learn onnxruntime
    python3 -I tools/ai/build.py <unpacked folder with model.onnx and vocab.txt> <folder for the labelled sentences>      (run it twice)
"""
import json, random, re, struct, sys, time, unicodedata
from pathlib import Path
import numpy as np
import scipy.sparse as sp
from sklearn.decomposition import PCA
from sklearn.linear_model import LogisticRegression

HERE = Path(__file__).resolve().parent
GAME = HERE.parent.parent / "game"
MODEL, CACHE = Path(sys.argv[1]), Path(sys.argv[2])
# Another size can be tried with a third and fourth argument: "dims,hidden,pairs,parts" and a folder to write to in place of the game's.
DIMS, HIDDEN, PAIRS, PARTS = [int(n) for n in sys.argv[3].split(",")] if len(sys.argv) > 3 else (192, 384, 32768, 48)
OUT = Path(sys.argv[4]) if len(sys.argv) > 4 else GAME / "data"
LONGEST, MEANING = 96, 128
# PAIRS:  # shared vectors for two words in a row, so that "school meals" is more than "school" and "meals"
# PARTS: each word vector is stored as 48 references into shared tables: 48 bytes instead of 768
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
kinds, asks = ["order"], []   # templates of questions: [kind, text with {x} for an order, {m} for a figure, {c} for a country]
lists = {}
for line in (HERE / "asks.txt").read_text().splitlines():
    if not line.strip() or line.startswith("#"): continue
    name, rest = line.split(": ", 1)
    if name.startswith("list "): lists[name[5:]] = [x.strip() for x in rest.split("|")]; continue
    if name not in kinds: kinds.append(name)
    asks += [(name, x.strip()) for x in rest.split("|")]
ways = ["up", "down"]

# A test sentence among the training phrases would make the score worthless.
tested = {line.split(" => ")[0].lower().strip() for line in (GAME / "tests/decisions.txt").read_text().splitlines() if " => " in line}
tested |= {line.split(" => ")[0].lower().strip() for line in (GAME / "tests/blind.txt").read_text().splitlines() if " => " in line}
tested |= {line.split(" => ")[0].lower().strip() for line in (GAME / "tests/questions.txt").read_text().splitlines() if " => " in line}
leaked = tested & {t.lower().strip() for t in texts + [a for _, a in asks]}
if leaked: sys.exit("test sentences among the training phrases: %s" % sorted(leaked))
if not (CACHE / "labelled.npz").exists():
    t0 = time.time()
    x = teacher([pieces(t) for t in texts])
    judge = LogisticRegression(C=20.0, max_iter=3000).fit(x, labels)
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
        for _ in range(75):
            q = list(parts)
            for k in range(len(q)):
                r = random.random()
                if r < 0.24 and q[k] in at:
                    close = np.argpartition(-(near @ near[at[q[k]]]), 12)[:12]
                    q[k] = whole[random.choice(list(close))]
                elif r < 0.31 and len(q) > 2: q[k] = ""
            made.append(random.choice(wraps).format(" ".join(w for w in q if w)))
    # Typing errors: the teacher reads the clean sentence, the small network the one with the error.
    slips = {}
    for i in random.sample(range(len(made)), len(made) // 8):
        q = made[i].split(); k = random.randrange(len(q)); w = q[k]
        if len(w) > 4:
            j = random.randrange(1, len(w) - 1)
            q[k] = random.choice([w[:j] + w[j + 1:], w[:j] + w[j + 1] + w[j] + w[j + 2:], w[:j] + w[j] + w[j:]]); slips[len(made) + len(slips)] = (i, " ".join(q))
    # Questions around the same phrases, and plain sentences that say more or less of something.
    marks = {}   # sentence number -> [kind, way]
    def asked(t):
        return t.format(x=random.choice(texts), y=random.choice(texts), m=random.choice(lists["figures"]), n=random.choice(lists["figures"]), c=random.choice(lists["countries"]), q=random.choice(["5", "10", "2", "3", "20", "50"]))
    first_mark = len(made) + len(slips); extra = []
    for name, t in asks:
        for _ in range(90 if "{" in t else 40): extra.append((asked(t), name, None))
    for t in texts * 12: extra.append((random.choice(wraps).format(t), "order", None))
    for w, verbs_ in (("up", lists["more"]), ("down", lists["fewer"])):
        for v in verbs_:
            for _ in range(160): extra.append((random.choice(["{} {}", "{} the {}", "we should {} {}", "{} our {}", "please {} {}", "i want to {} {}"]).format(v, random.choice(lists["things"])), "order", w))
    # The texts of the game itself, so that the small network knows what they mean.
    def strings(v):
        if isinstance(v, str):
            if " " in v and "{" not in v: yield v
        elif isinstance(v, dict):
            for z in v.values(): yield from strings(z)
        elif isinstance(v, list):
            for z in v: yield from strings(z)
    own = []
    for f in sorted((GAME / "data/content").glob("*.json")):
        for t in strings(json.loads(f.read_text())): own += [q.strip() for q in re.split(r"(?<=[.?!]) ", t) if len(q) > 8]
    for t in sorted(set(own)) * 3: extra.append((t, None, None))
    clean = made + [made[i] for i, _ in slips.values()] + [t for t, _, _ in extra]
    print("%d sentences, %d of them questions, pairs and texts of the game" % (len(clean), len(extra)), flush=True)
    made = [pieces(t) for t in made + [t for _, t in slips.values()] + [t for t, _, _ in extra]]
    source = [pieces(t) for t in clean]
    keep = [i for i in range(len(made)) if made[i] and source[i]]
    made = [made[i] for i in keep]; source = [source[i] for i in keep]
    told = [(-1, -1)] * first_mark + [(-1 if k is None else kinds.index(k), -1 if w is None else ways.index(w)) for _, k, w in extra]
    told = np.array([told[i] for i in keep], np.int8)
    v = teacher(source)
    p = judge.predict_proba(v).astype(np.float32)
    plane = PCA(MEANING, random_state=0).fit(v[::3]); print("the %d numbers of meaning keep %.0f%% of the teacher" % (MEANING, plane.explained_variance_ratio_.sum() * 100), flush=True)
    v = plane.transform(v); v = (v / np.linalg.norm(v, axis=1, keepdims=True)).astype(np.float32)
    flat = np.concatenate([np.array(m) for m in made]); ends = np.cumsum([len(m) for m in made])
    first = PCA(DIMS, random_state=0).fit_transform(teacher([[i] for i in range(len(vocab))]))
    np.savez(CACHE / "labelled.npz", told=told, v=v, flat=flat, ends=ends, p=p[:, [list(judge.classes_).index(c) for c in classes]], first=first, teach=judge.predict_proba(x))
    print("%d sentences labelled in %.0f s" % (len(made), time.time() - t0)); sys.exit()

# --- The small network: mean of word-piece vectors, one hidden layer, one output for each subject ---
d = np.load(CACHE / "labelled.npz")
made = np.split(d["flat"], d["ends"][:-1]); target = d["p"]; told = d["told"]
mine = [pieces(t) for t in texts]
sharp = np.eye(len(classes), dtype=np.float32)[[classes.index(l) for l in labels]]


keep_rows = [i for i, w in enumerate(vocab) if re.fullmatch(r"(##)?[a-z]+", w)]
slot = np.zeros(len(vocab), np.int64); slot[keep_rows] = np.arange(len(keep_rows))


def paired(row) -> np.ndarray:
    """The pieces and, behind them, each pair of neighbours. reader.gd numbers the pairs the same way."""
    r = np.asarray(row, np.int64); s = slot[r]
    if not len(r): return r
    return np.concatenate([r, [len(vocab) + (s[0] * 104729 + 1) % PAIRS], len(vocab) + (s[:-1] * 7919 + s[1:] * 104729) % PAIRS])   # the first word says much about what kind of sentence it is


def bag(rows: list) -> sp.csr_matrix:
    rows = [paired(r) for r in rows]
    n = np.array([max(1, len(r)) for r in rows])
    return sp.csr_matrix((np.repeat(1.0 / np.sqrt(n), [len(r) for r in rows]).astype(np.float32), (np.repeat(np.arange(len(rows)), [len(r) for r in rows]), np.concatenate([np.asarray(r, int) for r in rows if len(r)]))), (len(rows), len(vocab) + PAIRS))


x = sp.vstack([bag(made)] + [bag(mine)] * 12).tocsr()
extra_rows = len(texts) * 12
t = np.vstack([target ** 1.6 / (target ** 1.6).sum(1, keepdims=True)] + [sharp] * 12)
v = np.vstack([d["v"], np.zeros((extra_rows, MEANING), np.float32)])
told = np.vstack([told, np.full((extra_rows, 2), -1, np.int8)])
asks_row = (told[:, 0] > 0)   # the subject of a question is what it asks about: the teacher sees it less surely, so it counts for less
first = d["first"] if d["first"].shape[1] == DIMS else PCA(DIMS, random_state=0).fit_transform(teacher([[i] for i in range(len(vocab))]))
e = np.vstack([first / first.std() * 0.5, np.zeros((PAIRS, DIMS))]).astype(np.float32)
a = rng.normal(0, 1 / np.sqrt(DIMS), (DIMS, HIDDEN)).astype(np.float32); ab = np.zeros(HIDDEN, np.float32)
b = rng.normal(0, 1 / np.sqrt(HIDDEN), (HIDDEN, len(classes))).astype(np.float32); bb = np.zeros(len(classes), np.float32)
c = np.zeros((HIDDEN, len(kinds)), np.float32); cb = np.zeros(len(kinds), np.float32)
w = np.zeros((HIDDEN, 2), np.float32); wb = np.zeros(2, np.float32)
u = rng.normal(0, 1 / np.sqrt(HIDDEN), (HIDDEN, MEANING)).astype(np.float32); ub = np.zeros(MEANING, np.float32)
params = [e, a, ab, b, bb, c, cb, w, wb, u, ub]; m1 = [np.zeros_like(p) for p in params]; m2 = [np.zeros_like(p) for p in params]


def soft(z):
    z = np.exp(z - z.max(1, keepdims=True)); return z / z.sum(1, keepdims=True)


def run(x, drop=0.0):
    h0 = x @ e
    h1 = np.maximum(0, h0 @ a + ab)
    keep = (rng.random(h1.shape, dtype=np.float32) > drop) / np.float32(1 - drop) if drop else 1.0
    h1 = h1 * keep
    return h0, h1, soft(h1 @ b + bb), keep


def errors(part, h1, y):
    """What each output got wrong, as gradients."""
    n = len(part)
    g = (y - t[part]) / n * np.where(asks_row[part], 0.5, 1.0)[:, None].astype(np.float32)
    out = [g]
    for col, (m, mb) in enumerate(((c, cb), (w, wb))):
        want = told[part, col]; known = want >= 0
        z = soft(h1 @ m + mb); z[np.arange(n)[known], want[known]] -= 1; z[~known] = 0
        if col == 0: z[want == 0] *= 0.3   # there are far more orders than questions
        out.append(z / n * 0.7)
    o = h1 @ u + ub; known = (v[part] != 0).any(1)
    length = np.linalg.norm(o, axis=1, keepdims=True) + 1e-6; q = o / length
    out.append(np.where(known[:, None], -(v[part] - (q * v[part]).sum(1, keepdims=True) * q) / length, 0) / n * 2.0)
    return [z.astype(np.float32) for z in out]


def learn(grads, rate, step, first):
    for k, gr in enumerate(grads, first):
        sel = slice(None)
        if k == 0: sel, gr = gr
        p = params[k]
        m1[k][sel] = 0.9 * m1[k][sel] + 0.1 * gr; m2[k][sel] = 0.999 * m2[k][sel] + 0.001 * gr * gr
        p[sel] -= (rate * m1[k][sel] / (1 - 0.9 ** step) / (np.sqrt(m2[k][sel] / (1 - 0.999 ** step)) + 1e-8)).astype(np.float32)


def train(rounds, rate0, drop, words, size=384):
    global step
    for epoch in range(rounds):
        order = rng.permutation(x.shape[0]); rate = rate0 * (1 - epoch / rounds)
        for i in range(0, len(order), size):
            part = order[i:i + size]; xb = x[part]; step += 1
            if drop: xb.data = xb.data * (rng.random(len(xb.data)) > 0.08).astype(np.float32)   # a sentence should be understood with a word missing
            h0, h1, y, keep = run(xb, drop)
            gs = errors(part, h1, y)
            gh = sum(g @ m.T for g, m in zip(gs, (b, c, w, u))) * (h1 > 0) * keep
            grads = [h0.T @ gh, gh.sum(0)]
            for g in gs: grads += [h1.T @ g, g.sum(0)]
            if words:
                rows = np.unique(xb.indices)
                grads = [(rows, (xb.T @ (gh @ a.T))[rows])] + grads
            learn(grads, rate, step, 0 if words else 1)
        print("  round %d: %s, %.0f s" % (epoch + 1, score()[0], time.time() - t0), flush=True)


def score() -> tuple:
    """Sentences understood in each batch, and the misses."""
    right, total, batch, misses = [0] * 4, [0] * 4, 0, []
    for line in (GAME / "tests/decisions.txt").read_text().splitlines():
        if line.startswith("# Second"): batch = 1
        if line.startswith("# Third"): batch = 2
        if line.startswith("# Fourth"): batch = 3
        if line.startswith("#") or " => " not in line: continue
        said, want = line.split(" => ")
        y = run(bag([pieces(" ".join("them" if w.lower() in COUNTRIES else w for w in said.split()))]))[2][0]
        top = np.argsort(-y)[:3]; good = classes[top[0]] == want.split()[0]
        right[batch] += good; total[batch] += 1
        if not good: misses.append("  %-62s %-18s read as %s" % (said, want, ", ".join("%s %.2f" % (classes[i], y[i]) for i in top)))
    asked = [l.split(" => ") for l in (GAME / "tests/questions.txt").read_text().splitlines() if " => " in l and not l.startswith("#")]
    good = 0
    for said, want in asked:
        h1 = run(bag([pieces(" ".join("them" if w.lower().strip("?,.") in COUNTRIES else w for w in said.split()))]))[1]
        got = kinds[int((h1 @ c + cb).argmax())]; good += got == want.split()[0]
        if got != want.split()[0]: misses.append("  %-62s %-10s read as %s" % (said, want, got))
    return ", ".join("%d of %d" % x for x in zip(right, total)) + ", kinds %d of %d" % (good, len(asked)), misses


COUNTRIES = {"kenya", "japan", "poland", "haiti", "russia", "iran", "belgium", "belarus", "cuba", "ukraine", "africa", "france", "canada", "estonia", "nepal", "syria", "norway", "chinese"}
step, t0 = 0, time.time()
train(12, 0.0022, 0.2, True)
print("before compression: %s, %.0f s" % (score()[0], time.time() - t0))
# Compression: cut every vector into parts, and keep only a reference to the nearest of 256 shared ones. Words the phrases use weigh more.
from sklearn.cluster import KMeans
keep_rows = keep_rows + list(range(len(vocab), len(vocab) + PAIRS))
use = np.ones(len(vocab) + PAIRS); np.add.at(use, np.concatenate([paired(m) for m in mine if m]), 200.0)
width = DIMS // PARTS; book = np.zeros((PARTS, 256, width), np.float32); codes = np.zeros((len(keep_rows), PARTS), np.uint8)
for k in range(PARTS):
    part = e[keep_rows, k * width:(k + 1) * width]
    km = KMeans(256, n_init=1, max_iter=25, random_state=0).fit(part, sample_weight=use[keep_rows])
    book[k] = km.cluster_centers_; codes[:, k] = km.labels_
    e[keep_rows, k * width:(k + 1) * width] = book[k][codes[:, k]]
# The layers above get used to the rounded vectors.
train(3, 0.0006, 0.1, False)
result, misses = score()
print("\n".join(misses)); print("understood: %s, %.0f s" % (result, time.time() - t0))
right, asked = {"orders": 0, "questions": 0}, {"orders": 0, "questions": 0}
for line in (GAME / "tests/blind.txt").read_text().splitlines():
    if line.startswith("#") or " => " not in line: continue
    said, want = line.split(" => "); z = bag([pieces(said)]); which = "questions" if want in kinds else "orders"
    h1 = run(z)[1]; got = kinds[int((h1 @ c + cb).argmax())] if which == "questions" else classes[int((h1 @ b + bb).argmax())]
    asked[which] += 1; right[which] += got == want
print("sentences nobody tuned for: %s" % ", ".join("%d of %d %s" % (right[k], asked[k], k) for k in right))
# Words the phrases use and the vocabulary lacks: known to be spelled right.
spelled = sorted({w for p in texts for w in re.findall(r"[a-z]+", p.lower()) if w not in ids and len(w) > 3})
(OUT / "reader_words.txt").write_text("\n".join(vocab[i] for i in keep_rows if i < len(vocab)) + "\n\n" + "\n".join(classes) + "\n\n" + "\n".join(spelled) + "\n\n" + "\n".join(kinds))
with open(OUT / "reader.bin", "wb") as f:
    f.write(struct.pack("<8I", len(keep_rows) - PAIRS, DIMS, HIDDEN, len(classes), PARTS, PAIRS, len(kinds), MEANING))
    for p in (a.T, ab, b, bb, c, cb, w, wb, u.T, ub, book): f.write(p.astype("<f4").tobytes())
    f.write(codes.tobytes())
