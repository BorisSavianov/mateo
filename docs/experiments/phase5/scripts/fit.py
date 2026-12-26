# How sure is a score at each level? Fits the winning-chance curve to real results, one level at a time. Also slips per game under other limits.
import pickle, sys, math, collections, numpy as np
def cp(e):
    if e is None: return None
    if e.startswith('#'): return -1000 if '-' in e else 1000
    return max(-1000, min(1000, round(float(e) * 100)))
K = 0.00368208; win = lambda c, k=K: 100 / (1 + math.exp(-k * c))
G = [g for g in pickle.load(open(sys.argv[1], 'rb')) if g['e'] and not g['bot'] and len(g['s']) >= 20 and abs(g['w'] - g['b']) <= 100 and g['k'] in 'RC']
for lo, hi, name in [(800, 1280, 'below 800'), (1280, 1430, '800-1000'), (1430, 1580, '1000-1200'), (1580, 1790, '1200-1500'), (1790, 2015, '1500-1800'), (2015, 2600, 'above 1800')]:
    X, Y, I = [], [], []; bands = collections.defaultdict(list); lim = collections.Counter(); ng = 0
    for gi, g in enumerate(G):
        if not lo <= (g['w'] + g['b']) / 2 < hi or g['r'] not in ('1-0', '0-1', '1/2-1/2'): continue
        E = [cp(x) for x in g['e']]; n = len(E)
        if n and E[-1] is None: E[-1] = 1000 if n % 2 == 1 else -1000
        if any(x is None for x in E): continue
        ng += 1; y = {'1-0': 1, '0-1': 0, '1/2-1/2': .5}[g['r']]
        for i, c in enumerate(E):
            if i >= 10 and abs(c) < 1000: X.append(c); Y.append(y); I.append(gi); bands[min(9, abs(c) // 100)].append(y if c > 0 else 1 - y)
        W = [win(18)] + [win(c) for c in E]
        for i in range(n):
            d = (W[i] - W[i + 1]) * (1 if i % 2 == 0 else -1)
            for nm, a, b, c3 in (('5/10/15', 5, 10, 15), ('5/10/20', 5, 10, 20), ('5/12/25', 5, 12, 25)):
                if d >= a: lim[nm, 3 if d >= c3 else 2 if d >= b else 1] += 1
    X, Y, I = np.array(X, float), np.array(Y), np.array(I)
    def fit(X, Y):
        k = 0.003
        for _ in range(50): p = 1 / (1 + np.exp(-k * X)); g = ((Y - p) * X).sum(); h = (p * (1 - p) * X * X).sum(); k += g / h
        return k
    k = fit(X, Y); rng = np.random.default_rng(1); ids = np.unique(I); idx = {g: np.where(I == g)[0] for g in ids}; ks = []
    for _ in range(40): s = np.concatenate([idx[g] for g in rng.choice(ids, len(ids))]); ks.append(fit(X[s], Y[s]))
    print(f"{name:11s} {ng:4d} games: steepness {k:.5f} ± {np.std(ks):.5f} (Lichess {K:.5f}); a side 1, 2, 3, 5 pawns ahead scores {win(100,k):.0f}, {win(200,k):.0f}, {win(300,k):.0f}, {win(500,k):.0f}% (Lichess's formula {win(100):.0f}, {win(200):.0f}, {win(300):.0f}, {win(500):.0f})")
    print('            seen: ' + ', '.join(f'{b}-{b+1} pawns {100*np.mean(v):.0f}%' for b, v in sorted(bands.items())))
    print('            slips per player and game: ' + '; '.join(f"{nm}: inaccuracy {lim[nm,1]/ng/2:.1f}, mistake {lim[nm,2]/ng/2:.1f}, blunder {lim[nm,3]/ng/2:.1f}" for nm in ('5/10/15', '5/10/20', '5/12/25')))
