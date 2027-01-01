"""Does a link between countries survive inside countries over time? World Bank data 1996 to 2023, five-year changes, world trend removed.
   python3 within_countries.py   (needs numpy and the World Bank API). Still association: reverse cause and common causes stay possible."""
import json, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np
IND = {'order': 'GOV_WGI_PV.EST', 'honesty': 'GOV_WGI_CC.EST', 'voice': 'GOV_WGI_VA.EST', 'homicides': 'VC.IHR.PSRC.P5', 'battle': 'VC.BTL.DETH', 'jobless': 'SL.UEM.TOTL.ZS', 'poverty': 'SI.POV.DDAY', 'gini': 'SI.POV.GINI', 'income': 'NY.GDP.PCAP.KD', 'pop': 'SP.POP.TOTL', 'child': 'SH.DYN.MORT', 'water': 'SH.H2O.BASW.ZS', 'power': 'EG.ELC.ACCS.ZS', 'prices': 'FP.CPI.TOTL.ZG'}
def get(k):
    for db in ('', '&source=3'):
        try:
            r = json.load(urllib.request.urlopen(f'https://api.worldbank.org/v2/country/all/indicator/{IND[k]}?format=json&per_page=20000&date=1996:2023{db}', timeout=50))
            o = {(x['countryiso3code'], int(x['date'])): x['value'] for x in r[1] if x['value'] is not None and x['countryiso3code']}
            if o: return k, o
        except Exception as e: err = e
    return k, {}
D = dict(ThreadPoolExecutor(6).map(get, IND)); print({k: len(v) for k, v in D.items()})
real = {c for c in json.load(open(sys.argv[1]))['countries']}
def v(k, c, y):
    x = D[k].get((c, y))
    if k == 'battle' and x is None: x = 0
    if x is None: return None
    if k == 'battle': return np.log1p(x / max(D['pop'].get((c, y), 1e6) / 1e6, .01))
    if k in ('homicides', 'income', 'child', 'poverty'): return np.log1p(max(x, 0))
    return np.arcsinh(x) if k == 'prices' else x
def run(y, xs, gap=5):
    for name in ('between', 'within'):
        R = []
        for c in real:
            if name == 'between':
                a = [np.mean(z) if (z := [q for t in range(1996, 2024) if (q := v(k, c, t)) is not None]) else None for k in [y] + xs]
                if None not in a: R.append([0, c] + a)
            else:
                for t in range(1998, 2024 - gap, gap):
                    a = [None if (p := v(k, c, t)) is None or (q := v(k, c, t + gap)) is None else q - p for k in [y] + xs]
                    if None not in a: R.append([t, c] + a)
        if len(R) < 60: print(y, name, 'too few', len(R)); continue
        M = np.array([r[2:] for r in R], float); T = np.array([r[0] for r in R]); C = np.array([r[1] for r in R])
        for t in set(T): M[T == t] -= M[T == t].mean(0)
        M /= M.std(0); X, Y = M[:, 1:], M[:, 0]; B = np.linalg.lstsq(X, Y, rcond=None)[0]; r2 = 1 - ((Y - X @ B) ** 2).mean()
        rng = np.random.default_rng(1); ids = sorted(set(C)); S = []
        idx = {c: np.where(C == c)[0] for c in ids}
        for _ in range(300):
            s = np.concatenate([idx[c] for c in rng.choice(ids, len(ids))]); S.append(np.linalg.lstsq(X[s], Y[s], rcond=None)[0])
        sd = np.std(S, 0)
        print(f"{y:10} {name:8} n={len(R):4} explained {r2:4.0%}  " + ', '.join(f"{k} {b:+.2f}{'*' if abs(b) > 2 * e else ' '}" for k, b, e in zip(xs, B, sd)))
run('order', ['battle', 'honesty', 'voice', 'jobless', 'income', 'prices'])
run('order', ['homicides', 'battle', 'honesty', 'jobless'])
run('order', ['battle', 'jobless', 'income', 'prices'])
run('child', ['income', 'water', 'power', 'battle'])
run('homicides', ['jobless', 'honesty', 'income'])
