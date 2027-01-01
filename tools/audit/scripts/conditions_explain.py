"""Do published circumstances explain the figures across countries? Cross-validated share of the differences explained.
   python3 conditions_explain.py GAME_DIR   (needs numpy). Association between countries, not proof of cause."""
import json, sys
import numpy as np
g = sys.argv[1]
d = json.load(open(g + '/data/countries.json')); d = d.get('countries', d)
c = json.load(open(g + '/data/circumstances.json'))['countries']
LOG = {'homicides', 'battle_deaths', 'child_deaths', 'extreme_poverty', 'gdp', 'slums', 'unsentenced'}
def val(i, k):
    if k == 'income': return np.log(d[i]['start']['gdp'] * 1000 / d[i]['start']['pop'])
    x = d[i]['start'].get(k) if k in d[i]['start'] else (c.get(i, {}).get(k) or [0 if k == 'battle_deaths' else None])[0]
    return None if x is None else (np.log1p(float(x) / (d[i]['start']['pop'] if k == 'battle_deaths' else 1)) if k in LOG else float(x))
def fit(y, xs):
    R = [(i, [val(i, k) for k in xs], val(i, y)) for i in d]
    R = [r for r in R if None not in r[1] and r[2] is not None]
    X = np.array([r[1] for r in R]); Y = np.array([r[2] for r in R]); X = (X - X.mean(0)) / X.std(0)
    rng = np.random.default_rng(1); out = []
    for _ in range(20):
        f = rng.permutation(len(Y)) % 5; P = np.zeros(len(Y))
        for k in range(5):
            A = np.c_[np.ones((f != k).sum()), X[f != k]]; B = np.linalg.solve(A.T @ A + .5 * np.eye(A.shape[1]), A.T @ Y[f != k]); P[f == k] = np.c_[np.ones((f == k).sum()), X[f == k]] @ B
        out.append(1 - ((Y - P) ** 2).sum() / ((Y - Y.mean()) ** 2).sum())
    A = np.c_[np.ones(len(Y)), X]; B = np.linalg.lstsq(A, Y, rcond=None)[0]
    print(f"{y:12} n={len(Y):3} explained {np.mean(out):.0%}  per typical difference: " + ', '.join(f"{k} {b:+.1f}" for k, b in zip(xs, B[1:])))
fit('stability', ['income'])
fit('stability', ['homicides', 'battle_deaths', 'unemployment', 'integrity'])
fit('stability', ['homicides', 'battle_deaths', 'unemployment', 'integrity', 'freedom', 'gini', 'extreme_poverty', 'income'])
fit('child_deaths', ['income']); fit('child_deaths', ['income', 'doctors', 'water', 'electricity', 'literacy', 'battle_deaths'])
fit('homicides', ['income']); fit('homicides', ['income', 'gini', 'integrity', 'youth_idle', 'unsentenced'])
fit('income', ['electricity', 'internet', 'literacy', 'integrity', 'doctors'])
fit('integrity', ['bribery', 'freedom', 'income'])
