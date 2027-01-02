"""Which data may be looked at: docs/core/validation.md. Everything that measures reads through `open_at` and `OPEN`."""
import hashlib
from panel import RAW, at, near
ALL = sorted(RAW["pop"])
CHECK = {c for c in ALL if int(hashlib.sha256(b"statecraft-check-2027:" + c.encode()).hexdigest(), 16) % 3 == 0}
OPEN = [c for c in ALL if c not in CHECK]
FIRST, LAST = 1990, 2019


def open_at(name, c, year, reach=0, why=None):
    """Value of a year like panel.at, for open countries and years. `why` names the entry in docs/core/validation.md that allows more."""
    if why is None and (c in CHECK or not FIRST <= year <= LAST): raise PermissionError(f"sealed: {name} {c} {year}")
    if why is None and RAW[name].get(c):      # a straight line between published years must not reach behind the seal either
        s = {y: v for y, v in RAW[name][c].items() if FIRST <= int(y) <= LAST}
        if str(year) in s: return s[str(year)]
        lo = [int(y) for y in s if int(y) < year]; hi = [int(y) for y in s if int(y) > year]
        if lo and hi and min(hi) - max(lo) <= 10: a, b = max(lo), min(hi); return s[str(a)] + (s[str(b)] - s[str(a)]) * (year - a) / (b - a)
        ys = sorted(map(int, s), key=lambda y: abs(y - year)); return s[str(ys[0])] if ys and abs(ys[0] - year) <= reach else None
    return at(name, c, year, reach)


if __name__ == "__main__": print(len(OPEN), "open,", len(CHECK), "to check:", " ".join(sorted(CHECK)))
