#!/usr/bin/env python3
"""How much of what really happened from 2000 to 2018 do the links explain, on countries not used for fitting? Half the countries fit one size per variable, the other half judge it; 200 random halves.
Share explained: 1 = all, 0 = no better than the same change everywhere. Also with 'gap' (who is behind catches up). Noise in the start values flatters 'gap'."""
import json, numpy as np
d = json.load(open("results/replay.json")); rng = np.random.default_rng(1)
def r2(cols, y, tr, te):
    A = np.column_stack([np.ones(len(y))] + cols); b = np.linalg.lstsq(A[tr], y[tr], rcond=None)[0]
    lo, hi = np.percentile(y[tr], [2, 98]); p = A[te] @ b
    return 1 - np.sum((y[te] - p) ** 2) / np.sum((y[te] - y[tr].mean()) ** 2)
print("%-13s %5s %7s %7s %7s" % ("", "n", "links", "gap", "both")); al = []
for k, (y, o, g) in d.items():
    y, o, g = map(lambda a: np.array(a, float), (y, o, g)); y = np.clip(y, *np.percentile(y, [2, 98])); r = []
    for _ in range(200):
        p = rng.permutation(len(y)); h = len(y) // 2; r.append([r2(c, y, p[:h], p[h:]) for c in ([o], [g], [o, g])])
    m = np.median(r, 0); al.append(m); print("%-13s %5d %+7.2f %+7.2f %+7.2f" % (k, len(y), *m))
print("%-13s %5s %+7.2f %+7.2f %+7.2f" % ("average", "", *np.mean(al, 0)))
