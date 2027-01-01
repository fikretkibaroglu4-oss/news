#!/usr/bin/env python3
"""talks.py: RESEARCH PROTOTYPE, not game code. Can the engine alone value offers, answer and find a counter-offer, so that words decide nothing? Real figures from the game's data, sizes of behaviour D (judgement).
Worth of a term is counted in thousandths of the side's own yearly output, so the same thing is worth different amounts to different states."""
import json, random, statistics as st, itertools
W = json.load(open("../../game/data/countries.json"))["countries"]; L = json.load(open("../../game/data/circumstances.json"))["countries"]; world = json.load(open("../../game/data/world.json"))
class State:
    def __init__(s, c):
        x = W[c]; b = x["start"]; s.c = c; s.gdp = b["gdp"]; s.pop = b["pop"]; s.head = s.gdp * 1000 / max(.001, s.pop); s.debt = b["debt"]; s.free = b["freedom"]; s.order = b["stability"]; s.mil = b["milex"] * s.gdp / 100
        g = lambda k, o: (L.get(c, {}).get(k) or [o])[0]; s.dark = 100 - g("electricity", 100); s.old = g("old", 9); s.jobless = b["unemployment"]; s.buys = {p[0]: p[1] / 100 for p in x.get("buyers", [])}; s.near = set(x.get("neighbors", []))
        s.lend = 2 + s.debt / 25 + max(0, 50 - s.order) / 8                          # what lenders ask
S = {c: State(c) for c in W}
SIZE = {"power plant": [.5, 1, 2], "loan": [.5, 1, 3], "no tariffs": [1], "visas": [.01, .03, .1], "soldiers' base": [1], "joint patrols": [1], "gas at a fixed price": [.5, 1, 2], "arms": [.3, 1]}   # billions, millions of people, or yes
def worth(kind, size, years, giver, taker, trust):
    """(what the giver loses, what the taker gains), each in thousandths of its own output a year."""
    a, b = S[giver], S[taker]; k = 1000 / 20                                         # a thing worth x is spread over twenty years
    later = trust ** min(1, years / 10)                                                # what comes later counts as far as one believes it
    if kind == "power plant": return k * size / a.gdp, k * size / b.gdp * (.4 + .06 * b.dark)
    if kind == "loan": return 1000 * size * (.02 + .004 * b.lend * (1 - trust)) / a.gdp, 1000 * size * max(0, b.lend - 3) / 100 / b.gdp
    if kind == "no tariffs":                                                         # the giver opens its market
        sells = b.buys.get(giver, .002); return .3 + 2.5 * min(1, b.gdp / a.gdp) * .4, 1000 * sells * .25 * .08 * later
    if kind == "visas": share = size / a.pop; return 1000 * share * (.9 - .05 * a.old + .04 * a.jobless) * .5, 1000 * size * .3 * a.head / 1000 / b.gdp * .1
    if kind == "soldiers' base": return 2.0 * (1 + .01 * a.free) * (1 if taker in RIVALS.get(giver, ()) else .6) , 1.2 * (b.mil / b.gdp * 40) * (1 if b.mil > 10 else .15)
    if kind == "joint patrols": return .15, .15 + (.5 if giver in b.near else 0) + .01 * max(0, 50 - b.order) * (giver in b.near)
    if kind == "gas at a fixed price": return k * size * .6 / a.gdp * 2, k * size * .5 / b.gdp * 2 * later
    if kind == "arms": return k * size * .7 / a.gdp, k * size / b.gdp * (1 + .02 * max(0, 50 - b.order)) * .8
RIVALS = {}
for t in world["tensions"]: RIVALS.setdefault(t["a"], set()).add(t["b"]); RIVALS.setdefault(t["b"], set()).add(t["a"])
def value(deal, a, b, trust):
    """Net worth of a deal for both. deal: [(giver 'a' or 'b', kind, size)], ten years."""
    va = vb = 0
    for g, k, n in deal:
        lose, gain = worth(k, n, 10, *((a, b) if g == "a" else (b, a)), trust)
        if g == "a": va -= lose; vb += gain
        else: vb -= lose; va += gain
    return va, vb
WANT = .05                                                                            # nobody signs for nothing
def answer(deal, a, b, trust):
    """b answers an offer of a: yes; or the nearest deal (fewest changes, then fairest) that both would sign; or no, and why."""
    va, vb = value(deal, a, b, trust)
    if vb >= WANT: return "yes", deal, (va, vb)
    have = {(g, k) for g, k, _ in deal}; steps = []
    for i, (g, k, n) in enumerate(deal):
        steps += [deal[:i] + [(g, k, m)] + deal[i + 1:] for m in SIZE[k] if m != n] + [deal[:i] + deal[i + 1:]]
    steps += [deal + [(g, k, n)] for g in "ab" for k in SIZE for n in SIZE[k] if (g, k) not in have]
    for more in (steps, [y for x in steps[:40] for y in [x + [(g, k, n)] for g in "ab" for k in SIZE for n in SIZE[k] if (g, k) not in {(p, q) for p, q, _ in x}]]):
        ok = [(min(v), d, v) for d in more if d for v in [value(d, a, b, trust)] if min(v) >= WANT]
        if ok: _, d, v = max(ok, key=lambda x: x[0]); return "counter", d, v
    other = [(min(v), d, v) for g, h in [("a", "b")] for k in SIZE for n in SIZE[k] for q in SIZE if q != k for m in SIZE[q] for d in [[(g, k, n), (h, q, m)]] for v in [value(d, a, b, trust)] if min(v) >= 4 * WANT]
    if other: _, d, v = max(other, key=lambda x: x[0]); return "something else", d, v    # a wholly different swap, only if clearly worth the trouble
    return "no", deal, (va, vb)
def say(d): return "; ".join(("we: " if g == "a" else "they: ") + k + ("" if SIZE[k] == [1] else " %g" % n) for g, k, n in d)
if __name__ == "__main__":
    r = random.Random(7); C = list(W); out = {"yes": 0, "counter": 0, "something else": 0, "no": 0}; miss = hurt = 0
    for _ in range(1500):
        a, b = r.sample(C, 2); t = r.uniform(.3, .95); ks = list(SIZE); d = [("a", k, r.choice(SIZE[k])) for k in [r.choice(ks)]] + [("b", k, r.choice(SIZE[k])) for k in [r.choice(ks)]]
        w, e, v = answer(d, a, b, t); out[w] += 1
        if w != "no" and v[1] < WANT or w in ("counter", "something else") and v[0] < WANT: hurt += 1
        if w == "no": miss += any(min(value([("a", k, n), ("b", q, m)], a, b, t)) >= WANT for k in ks for n in SIZE[k] for q in ks for m in SIZE[q])
    print("1500 random offers between random states:", out, "| signed against own interest:", hurt, "| refused although some small swap would have pleased both:", miss)
    off = [("a", "power plant", 1), ("b", "soldiers' base", 1)]; seen = {}
    for b in C:
        if b != "USA": w, d, v = answer(off, "USA", b, .7); seen.setdefault(w if w != "counter" else "counter: " + say([x for x in d if x not in off] or d), []).append(b)
    print("USA offers a power plant for a base, 195 answers:", {k: len(v) for k, v in sorted(seen.items(), key=lambda x: -len(x[1]))[:8]}, "different answers:", len(seen))
    for a, b, d in [("KEN", "ETH", [("a", "no tariffs", 1), ("b", "gas at a fixed price", 1)]), ("DEU", "NGA", [("a", "visas", .03), ("b", "joint patrols", 1)]), ("TUR", "GRC", [("a", "no tariffs", 1), ("b", "soldiers' base", 1)]), ("CHN", "LAO", [("a", "loan", 3), ("b", "soldiers' base", 1)])]:
        for t in (.9, .4): w, e, v = answer(d, a, b, t); print("%s to %s, trust %.1f: %s -> %s%s  worth to us %+.2f, to them %+.2f" % (a, b, t, say(d), w, "" if w in ("yes", "no") else " " + say(e), *v))
