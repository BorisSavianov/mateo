# Can the board prove why a Brilliant or Strong move was good? Searches each one (3,000,000 positions, three lines), as the second pass does, and applies the reasons' rules to the best and second-best line.
import subprocess, json, sys, math, chess, collections
from concurrent.futures import ThreadPoolExecutor
exe, net, cands, lines, out = sys.argv[1:6]; E='docs/experiments/phase5/'; sys.path.insert(0, E+'scripts')
wc = lambda e: (100.0 if e[1] > 0 else 0.0) if e[0] == 'mate' else 50 + 50 * (2 / (1 + math.exp(-0.00368208 * max(-1000, min(1000, e[1])))) - 1)
def deep(fen):
    p = subprocess.Popen([exe], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1); r = {}
    for x in (f'setoption name EvalFile value {net}', 'setoption name Hash value 64', 'setoption name MultiPV value 3', 'position fen ' + fen, 'go nodes 3000000'): p.stdin.write(x + '\n')
    p.stdin.flush()
    for l in p.stdout:
        t = l.split()
        if l.startswith('bestmove'): break
        if 'multipv' in t and 'score' in t and 'lowerbound' not in t and 'upperbound' not in t: i = t.index('score'); r[int(t[t.index('multipv') + 1])] = [t[i + 1], int(t[i + 2]), t[t.index('pv') + 1:][:12]]
    p.stdin.write('quit\n'); p.stdin.flush(); p.wait(); return [r[k] for k in sorted(r)]
S = json.load(open(cands)); J = [('Brilliant', r['f'], r['u']) for r in S if (r['best'] or r['loss'] < 2) and r['after'] >= 50 and not r['chk'] and r['choice'] >= 2 and r['second'] < 90 and r['i'] >= 0 and r['after'] - r['second'] >= 5 and r['p'] < 1/3]
have = {(f, u) for _, f, u in J}; w2 = lambda e: wc((e['k'], e['v']))
for g in json.load(open(lines)):
    for i, u in enumerate(g['u']):
        a = g['a'][i]
        if not a.get('2') or a['1']['pv'][0] != u or g['p'][i].get(u, 0) >= 1/3: continue
        q = chess.Board(g['f'][i]); m = chess.Move.from_uci(u)
        if q.is_capture(m) and i and chess.Move.from_uci(g['u'][i-1]).to_square == m.to_square and chess.Board(g['f'][i-1]).is_capture(chess.Move.from_uci(g['u'][i-1])): continue
        if w2(a['1']) - w2(a['2']) >= 10 and w2(a['1']) > 10 and w2(a['2']) < 90 and (g['f'][i], u) not in have: J.append(('Strong', g['f'][i], u))
print(collections.Counter(j[0] for j in J), flush=True)
with ThreadPoolExecutor(4) as x: R = list(x.map(lambda j: deep(j[1]), J))
json.dump([dict(k=k, f=f, u=u, l=l) for (k, f, u), l in zip(J, R)], open(out, 'w')); print('saved')
