# How often does a smaller search give a played move the same label as a 3M-node search?
import json, glob, math, sys, collections
def cp(x): return (1000 if x['v'] > 0 else -1000) if x['k'] == 'mate' else max(-1000, min(1000, x['v']))
def win(c): return 50 + 50 * (2 / (1 + math.exp(-0.00368208 * c)) - 1)
def label(d): return 0 if d < 5 else 1 if d < 10 else 2 if d < 15 else 3
B = ['100000', '200000', '300000', '600000', '1000000', '3000000']; F = sorted(glob.glob(sys.argv[1] + '/budget-*.json')); same = collections.Counter(); far = collections.Counter(); best = collections.Counter(); n = nb = 0; dev = collections.defaultdict(list); ms = collections.defaultdict(list); kinds = collections.Counter(); m3 = []; dep = collections.defaultdict(list); missed = collections.Counter(); serious = 0
for f in F:
    d = json.load(open(f)); R = d['rows']
    for i in range(len(R) - 1):
        if any(R[j]['one'][b] is None for j in (i, i + 1) for b in B): continue
        L = {}
        for b in B:
            a, z = R[i]['one'][b], R[i + 1]['one'][b]; loss = max(0, win(cp(a)) - (100 - win(cp(z)))); 
            if a['m'] == d['moves'][i]: loss = 0
            L[b] = loss; dev[b].append(abs(win(cp(a)) - win(cp(R[i]['one'][B[-1]])))); ms[b].append(a['ms']); dep[b].append(a['d']); best[b] += a['m'] == R[i]['one'][B[-1]]['m']
        ref = label(L[B[-1]]); n += 1; kinds[ref] += 1; serious += ref >= 2
        for b in B: same[b] += label(L[b]) == ref; far[b] += abs(label(L[b]) - ref) >= 2; missed[b] += ref >= 2 and label(L[b]) == 0
        m3.append(R[i]['three']['1']['m'] == R[i]['one'][B[-1]]['m'])
print(len(F), 'games,', n, 'moves; labels at 3M nodes: good', kinds[0], 'inaccuracy', kinds[1], 'mistake', kinds[2], 'blunder', kinds[3])
for b in B: s = sorted(dev[b]); print(f'{int(b):>9,} nodes: same label {100*same[b]/n:5.1f}%  off by two or more steps {100*far[b]/n:4.1f}%  mistakes or blunders called fine {missed[b]}/{serious}  same best move {100*best[b]/n:5.1f}%  win chance differs: median {s[len(s)//2]:.1f}, 95% under {s[int(len(s)*.95)]:.1f} points')
print('1M nodes with three lines, same best move as 3M with one: %.1f%%' % (100 * sum(m3) / n))
