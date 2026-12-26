# Phase 4's test of the search size, repeated with the blunder limit at 20: how many labels stay the same against a search ten times as long?
import json, sys, glob, math, collections
D = [json.load(open(f)) for f in sorted(glob.glob(sys.argv[1] + '/budget-*.json'))]
wc = lambda e: (100.0 if e['v'] > 0 else 0.0) if e['k'] == 'mate' else 50 + 50 * (2 / (1 + math.exp(-0.00368208 * max(-1000, min(1000, e['v'])))) - 1)
lab = lambda d, big: 3 if d >= big else 2 if d >= 10 else 1 if d >= 5 else 0
for big in (15, 20):
    for size in ('100000', '300000', '600000'):
        same = n = flagged = fsame = bad = badfine = finebad = 0; steps = collections.Counter()
        for g in D:
            R = g['rows']; M = g['moves']
            for i in range(len(M)):
                if i + 1 >= len(R): continue
                L = []
                for s in (size, '3000000'):
                    a, z = R[i]['one'].get(s), R[i + 1]['one'].get(s)
                    if not a or not z: break
                    L.append(lab(0 if a['m'] == M[i] else max(0, wc(a) - (100 - wc(z))), big))
                if len(L) < 2: continue
                n += 1; same += L[0] == L[1]; steps[abs(L[0] - L[1])] += 1
                if max(L): flagged += 1; fsame += L[0] == L[1]
                if L[1] >= 2: bad += 1; badfine += L[0] == 0
                if L[1] == 0: finebad += L[0] >= 2
        print(f"blunder at {big}, {size:>7} positions: {n} moves, same label {100*same/n:.1f}%; of {flagged} flagged by either, {100*fsame/flagged:.0f}% the same; of {bad} mistakes and blunders, {badfine} called fine; fine moves called a mistake: {finebad}; steps apart {dict(steps)}")
