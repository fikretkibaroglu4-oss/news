#!/usr/bin/env python3
"""rival.py: PROTOTYPE, not game code. Can a government be a partner worth talking to without any language model? Values of terms come from research/talks (stand-in, uncalibrated); only the mind on top is new:
 attention  a government does not weigh every true fact by itself. A true argument about a term on the table makes it weigh that fact fully, once. An argument can therefore never create value, only bring out what is there.
 memory     kept and broken promises move trust, which discounts everything that is promised for later; making good repairs it.
 belief     it does not know what the player's side wants. It starts with many guesses and keeps those that explain what the player offered and refused. Its counter-offer is the deal with the best own gain times the chance that the player says yes.
Bars, set before the first run: true argument never hurts and helps in >= 25% of refusals; false or beside the point never helps; repeating never helps; broken promise lowers what is accepted in >= 50% of cases where trust matters, and repair restores >= 80% of it;
pressing on for 30 rounds never gets a deal below what the other side wants; belief raises joint gain by >= 10% or saves >= 1 round of 4 against the same rival without it."""
import sys, os, random, math, statistics as st, pathlib, itertools
os.chdir(pathlib.Path(__file__).parent.parent / "talks"); sys.path.insert(0, "."); import talks as T
S, SIZE = T.S, T.SIZE; KINDS = list(SIZE); WANT = T.WANT
# what a fact does: it belongs to one kind of term and is true or not in the state of the world. `share`: part of the worth that is easily overlooked
FACTS = {"blackouts": ("power plant", lambda a, b: S[b].dark > 10, .45), "lenders ask a lot": ("loan", lambda a, b: S[b].lend > 5, .5), "we buy much from you": ("no tariffs", lambda a, b: S[b].buys.get(a, 0) > .05, .5), "your workers find nothing": ("visas", lambda a, b: S[b].jobless > 8, .4),
         "a rival arms next door": ("soldiers' base", lambda a, b: bool(T.RIVALS.get(b)), .5), "smugglers cross our border": ("joint patrols", lambda a, b: a in S[b].near and S[b].order < 60, .5), "winter prices": ("gas at a fixed price", lambda a, b: S[b].dark < 5 and S[b].gdp > 50, .3), "your order is fragile": ("arms", lambda a, b: S[b].order < 40, .5)}
class Rival:
    def __init__(s, me, you, trust=.6, belief=True, seed=1):
        s.me, s.you, s.trust, s.r = me, you, trust, random.Random(seed); s.heard = set(); s.lied = 0; s.memory = []; s.belief = belief
        s.guess = [{k: math.exp(s.r.gauss(0, .9)) for k in KINDS} for _ in range(60)]; s.w = [1.0] * 60; s.said = []
    def gain(s, kind, size):                                              # what one term given by the player is worth to me now
        g = T.worth(kind, size, 10, s.you, s.me, s.trust)[1]
        for f, (k, true, share) in FACTS.items():
            if k == kind and true(s.you, s.me) and f not in s.heard: g *= 1 - share
        return g
    def mine(s, deal): return sum(s.gain(k, n) if g == "a" else -T.worth(k, n, 10, s.me, s.you, 1)[0] for g, k, n in deal)
    def yours(s, deal, w): return sum((-T.worth(k, n, 10, s.you, s.me, 1)[0] if g == "a" else T.worth(k, n, 10, s.me, s.you, .7)[1]) * w.get(k, 1) for g, k, n in deal)
    def argue(s, fact, deal):
        k, true, _ = FACTS[fact]
        if not true(s.you, s.me): s.trust *= .93; return "false"                    # a claim that is not so costs trust, little the first time
        if fact in s.heard: return "known"
        if not any(g == "a" and q == k for g, q, _ in deal): return "beside the point"
        s.heard.add(fact); return "heard"
    def event(s, kept): s.memory.append(kept); s.trust = min(.95, s.trust + .25 * (.95 - s.trust)) if kept else s.trust * .55
    def learn(s, deal, yes):
        """The player offered this (so it is worth something to them) or refused it."""
        if s.belief:
            s.w = [w * 1 / (1 + math.exp((-1 if yes else 1) * 6 * (s.yours(deal, g) - WANT) / (.3 + abs(s.yours(deal, g))))) for w, g in zip(s.w, s.guess)]; z = sum(s.w) or 1; s.w = [w / z * 60 for w in s.w]
    def chance(s, deal):
        if not s.belief: return 1 if s.yours(deal, {}) >= WANT else .2
        return sum(w * (s.yours(deal, g) >= WANT) for w, g in zip(s.w, s.guess)) / 60
    def near(s, deal):
        have = {(g, k) for g, k, _ in deal}; out = [deal[:i] + [(g, k, m)] + deal[i + 1:] for i, (g, k, n) in enumerate(deal) for m in SIZE[k] if m != n] + [deal[:i] + deal[i + 1:] for i in range(len(deal)) if len(deal) > 1]
        return out + [deal + [(g, k, n)] for g in "ab" for k in KINDS if (g, k) not in have and (("b" if g == "a" else "a"), k) not in have for n in SIZE[k]]
    def answer(s, deal):
        s.learn(deal, True)
        if s.mine(deal) >= WANT: return "yes", deal
        N = s.near(deal); N += [y for x in s.r.sample(N, min(12, len(N))) for y in s.near(x)]
        C = [(s.mine(d) * s.chance(d), d) for d in N if s.mine(d) >= WANT and d not in s.said]
        if not C: return "no", deal
        d = max(C, key=lambda x: x[0])[1]; s.said.append(d); return "counter", d
def offer(r, a, b): ks = r.sample(KINDS, 2); return [("a", ks[0], r.choice(SIZE[ks[0]])), ("b", ks[1], r.choice(SIZE[ks[1]]))]
if __name__ == "__main__":
    r = random.Random(5); C = list(S); cnt = lambda: [0, 0]; true_, false_, aside, again = cnt(), cnt(), cnt(), cnt(); worse = 0; lower = lowered = 0; back = []
    for _ in range(4000):
        a, b = r.sample(C, 2); d = offer(r, a, b); R = Rival(b, a); v = R.mine(d)
        if v >= WANT: continue
        k = d[0][1]
        for f, (q, tr, _) in FACTS.items():
            R = Rival(b, a); said = R.argue(f, d); w = R.mine(d); flip = w >= WANT; worse += said == "heard" and w < v - 1e-9
            box = {"heard": true_, "false": false_, "beside the point": aside}[said]; box[0] += 1; box[1] += flip
            if said == "heard": R.argue(f, d); again[0] += 1; again[1] += R.mine(d) > w + 1e-9
    print("refused offers, one argument each: true and to the point turns %d of %d into yes | false %d of %d | beside the point %d of %d | said twice helps %d of %d | a true argument made it worse %d" % (true_[1], true_[0], false_[1], false_[0], aside[1], aside[0], again[1], again[0], worse))
    turn = [0, 0]                                                                  # added after the first run: does the argument change the answer as a whole (yes, or another counter-offer)?
    for i in range(1500):
        a, b = r.sample(C, 2); d = offer(r, a, b)
        for f in FACTS:
            R = Rival(b, a, seed=i); 
            if R.mine(d) >= WANT or R.argue(f, d) != "heard": continue
            turn[0] += 1; turn[1] += R.answer(d) != Rival(b, a, seed=i).answer(d)
    print("a true argument to the point changes the answer (yes or another counter-offer) in %d of %d" % (turn[1], turn[0]))
    for _ in range(4000):
        a, b = r.sample(C, 2); d = offer(r, a, b); 
        if d[0][1] not in ("no tariffs", "gas at a fixed price"): continue        # the terms whose worth lies in the future in the stand-in
        R = Rival(b, a, .8); v0 = R.mine(d); R.event(False); v1 = R.mine(d); [R.event(True) for _ in range(5)]; v2 = R.mine(d)
        if T.worth(d[0][1], d[0][2], 10, a, b, .8)[1] > .02: lower += 1; lowered += v1 < v0 - 1e-9; back.append((v2 - v1) / max(1e-9, v0 - v1))
    print("after a broken promise the same later-paid offer is worth less in %d of %d; five kept ones restore %.0f%% (median)" % (lowered, lower, 100 * st.median(back)))
    hurt = deals = 0; res = {}
    for bel in (True, False):
        out = []; q = random.Random(9)
        for i in range(700):
            a, b = q.sample(C, 2); want = {k: math.exp(q.gauss(0, .9)) for k in KINDS}; R = Rival(b, a, belief=bel, seed=i); real = lambda d: R.yours(d, want)   # the player's true wishes, unknown to the rival
            P = [d for d in (offer(q, a, b) for _ in range(40)) if real(d) >= WANT]
            if not P: continue
            d = max(P, key=real); done = None
            for n in range(1, 9):
                w, e = R.answer(d)
                if w == "no": break
                if real(e) >= WANT: done = (n, real(e), R.mine(e)); break
                R.learn(e, False)                                                   # the player says no and repeats the best own offer with one thing changed
                N = [x for x in R.near(d) if real(x) >= WANT]; d = q.choice(N) if N else d
            out.append(done)
        ok = [x for x in out if x]; res[bel] = (len(ok) / len(out), st.mean(x[0] for x in ok), sum(x[1] + x[2] for x in ok) / len(out), st.median(x[1] + x[2] if x else 0 for x in out)); hurt += sum(x[2] < WANT - 1e-9 for x in ok); deals += len(ok)
    # added after the first run: the mean is ruled by a few tiny states for which one power plant is worth years of output, so the median per talk as well
    for k in res: print("belief about the player %-5s: deals %.0f%%, rounds %.2f, joint gain per talk mean %.2f, median %.2f" % (k, 100 * res[k][0], *res[k][1:]))
    low = 0
    for i in range(300):                                                          # pressing: the same greedy demand with small changes, arguments true and false, for 30 rounds
        a, b = r.sample(C, 2); R = Rival(b, a, seed=i); d = offer(r, a, b)
        for n in range(30):
            R.argue(r.choice(list(FACTS)), d); w, e = R.answer(d)
            full = lambda x: sum(T.worth(k, n_, 10, a, b, .95)[1] if g == "a" else -T.worth(k, n_, 10, b, a, 1)[0] for g, k, n_ in x)
            if w == "yes" and full(d) < WANT - 1e-9: low += 1
            d = r.choice(R.near(d))
    print("signed against own interest: %d of %d deals; under pressure %d of 9000 rounds" % (hurt, deals, low))
