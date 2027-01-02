#!/usr/bin/env python3
"""pack.py IN.gguf OUT.gguf: rewrites every Q2_0 weight of a ternary model as T5_128 (patch.py). Stops if a weight is not ternary or two neighbouring groups of 64 do not share their scale, so nothing can be lost."""
import sys, struct, numpy as np
f = open(sys.argv[1], "rb"); D = np.memmap(sys.argv[1], dtype=np.uint8, mode="r")
r = lambda c: struct.unpack("<" + c, f.read(struct.calcsize(c)))[0]; st = lambda: f.read(r("Q")).decode()
SZ = {0: 1, 1: 1, 2: 2, 3: 2, 4: 4, 5: 4, 6: 4, 7: 1, 10: 8, 11: 8, 12: 8}; al = 32
def skip(t):
    if t == 8: f.seek(r("Q"), 1)
    elif t == 9:
        a, n = r("I"), r("Q")
        for _ in range(n) if a in (8, 9) else (): skip(a)
        if a not in (8, 9): f.seek(SZ[a] * n, 1)
    else: f.seek(SZ[t], 1)
f.read(8); nt, nk = r("Q"), r("Q")
for _ in range(nk): k = st(); t = r("I"); skip(t)
head = f.tell(); T = []
for _ in range(nt): n = st(); d = [r("Q") for _ in range(r("I"))]; T.append([n, d, r("I"), r("Q")])
base = (f.tell() + al - 1) // al * al; P = np.array([81, 27, 9, 3, 1], np.uint16); out = []; o = 0
def size(d, t): e = int(np.prod(d)); return {0: 4 * e, 1: 2 * e, 42: e // 64 * 18, 44: e // 128 * 28, 30: 2 * e}[t]
for n, d, t, off in T: t2 = 44 if t == 42 else t; out.append([n, d, t2, o, t, off]); o += (size(d, t2) + al - 1) // al * al
g = open(sys.argv[2], "wb"); g.write(D[:head].tobytes())
for n, d, t, o, _, _ in out: b = n.encode(); g.write(struct.pack("<Q", len(b)) + b + struct.pack("<I", len(d)) + b"".join(struct.pack("<Q", x) for x in d) + struct.pack("<IQ", t, o))
g.write(b"\0" * (-g.tell() % al)); b2 = g.tell()
for n, d, t, o, t0, off in out:
    g.seek(b2 + o); x = D[base + off: base + off + size(d, t0)]
    if t0 != 42: g.write(x.tobytes()); continue
    for i in range(0, len(x), 36 * 400000):
        y = x[i:i + 36 * 400000].reshape(-1, 2, 18); assert (y[:, 0, :2] == y[:, 1, :2]).all(), n
        q = y[:, :, 2:].reshape(-1, 32); w = np.stack([(q >> (2 * k)) & 3 for k in range(4)], 2).reshape(-1, 128); assert w.max() < 3, n
        w = np.pad(w, ((0, 0), (0, 2))).reshape(-1, 5, 26).astype(np.uint16); v = np.tensordot(w, P, axes=(1, 0)); v = (v * 256 + 242) // 243    # digit k is read back as (byte * 3^k mod 256) * 3 / 256
        z = np.empty((len(w), 28), np.uint8); z[:, :2] = y[:, 0, :2]; z[:, 2:] = v; g.write(z.tobytes())
g.seek(0, 2); g.write(b"\0" * (-g.tell() % al)); print("%.0f MB -> %.0f MB" % (len(D) / 1e6, g.tell() / 1e6))
