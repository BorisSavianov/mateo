# Both halves of the label test together: 8 whole games, one thread per position, table cleared before each.
import json, glob, math, sys, collections
def cp(x): return (1000 if x['v'] > 0 else -1000) if x['k'] == 'mate' else max(-1000, min(1000, x['v']))
def win(c): return 50 + 50 * (2 / (1 + math.exp(-0.00368208 * c)) - 1)
def label(d): return 0 if d < 5 else 1 if d < 10 else 2 if d < 15 else 3
R = sys.argv[1]; G = json.load(open(R + '/games.json')); late = collections.defaultdict(dict); B = ['100000', '200000', '300000', '600000', '1000000', '3000000']
for x in json.load(open(R + '/late.json')): late[x['g']][x['i']] = x['one']
def table(name, pick):
    n = 0; same = collections.Counter(); far = collections.Counter(); fine = collections.Counter(); false = collections.Counter(); either = collections.Counter(); both = collections.Counter(); kinds = collections.Counter()
    for g, d in enumerate(G):
        one = {i: r['one'] for i, r in enumerate(json.load(open(f'{R}/budget-{g}.json'))['rows'])}; one.update(late[g])
        for i in range(len(d['moves'])):
            if not pick(i) or i not in one or i + 1 not in one or any(one[j][b] is None for j in (i, i + 1) for b in B): continue
            L = {}
            for b in B: a, z = one[i][b], one[i + 1][b]; L[b] = label(0 if a['m'] == d['moves'][i] else max(0, win(cp(a)) - (100 - win(cp(z)))))
            r = L[B[-1]]; n += 1; kinds[r] += 1
            for b in B:
                same[b] += L[b] == r; far[b] += abs(L[b] - r) >= 2; fine[b] += r >= 2 and L[b] == 0; false[b] += r == 0 and L[b] >= 2
                if r or L[b]: either[b] += 1; both[b] += L[b] == r
    print(f'{name}: {n} moves, at 3M: fine {kinds[0]}, inaccuracy {kinds[1]}, mistake {kinds[2]}, blunder {kinds[3]}')
    for b in B[:-1]: print(f'  {int(b):>9,}: same label {100*same[b]/n:.1f}%, among flagged moves {both[b]}/{either[b]} = {100*both[b]/max(1,either[b]):.0f}%, two steps off {far[b]}, mistakes or blunders called fine {fine[b]} of {kinds[2]+kinds[3]}, fine moves called mistakes {false[b]}')
table('whole games', lambda i: True); table('first 49 half-moves', lambda i: i < 49); table('from half-move 49 on', lambda i: i >= 49)
