# Does a search of 3 million positions with three lines agree with the praise labels found at 400,000?
import subprocess, json, sys, math, chess
from concurrent.futures import ThreadPoolExecutor
exe, net, W = sys.argv[1], sys.argv[2], int(sys.argv[3]); LIM = lambda v: max(-1000, min(1000, v))
wc = lambda e: (100.0 if e[1] > 0 else 0.0) if e[0] == 'mate' else 50 + 50 * (2 / (1 + math.exp(-0.00368208 * LIM(e[1]))) - 1)
def deep(job):
    fen, u = job; p = subprocess.Popen([exe], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1); r = {}
    for x in (f'setoption name EvalFile value {net}', 'setoption name Hash value 64', 'setoption name MultiPV value 3', 'position fen ' + fen, 'go nodes 3000000'): p.stdin.write(x + '\n')
    p.stdin.flush()
    for l in p.stdout:
        t = l.split()
        if l.startswith('bestmove'): break
        if 'multipv' in t and 'score' in t and 'lowerbound' not in t and 'upperbound' not in t: i = t.index('score'); r[int(t[t.index('multipv') + 1])] = (t[t.index('pv') + 1], (t[i + 1], int(t[i + 2])))
    p.stdin.write('quit\n'); p.stdin.flush(); p.wait(); return r
def run(name, jobs, ok):
    with ThreadPoolExecutor(W) as x: R = list(x.map(deep, jobs))
    n = 0; no = []
    for (fen, u), r in zip(jobs, R):
        L = [(m, wc(s)) for m, s in (r[k] for k in sorted(r))]; mine = next((w for m, w in L if m == u), None); rest = max((w for m, w in L if m != u), default=0); top = L[0][1]
        if mine is not None and ok(top, mine, rest): n += 1
        else: no.append((chess.Board(fen).san(chess.Move.from_uci(u)), [(chess.Board(fen).san(chess.Move.from_uci(m)), round(w)) for m, w in L]))
    print(f'{name}: the deeper search agrees with {n} of {len(jobs)}'); [print('   ', *q) for q in no[:12]]
S = json.load(open(sys.argv[4])); B = [(r['f'], r['u']) for r in S if (r['best'] or r['loss'] < 2) and r['after'] >= 50 and not r['chk'] and r['choice'] >= 2 and r['second'] < 90 and r['i'] >= 0 and r['after'] - r['second'] >= 5 and r['p'] < 1/3]
run('Brilliant', B, lambda top, mine, rest: top - mine < 2 and mine >= 50 and rest < 90 and mine - rest >= 5)
G = json.load(open(sys.argv[5])); K = []; w2 = lambda e: wc((e['k'], e['v']))
for g in G:
    for i, u in enumerate(g['u']):
        a = g['a'][i]
        if not a.get('2') or a['1']['pv'][0] != u or g['p'][i].get(u, 0) >= 1/3: continue
        q = chess.Board(g['f'][i]); m = chess.Move.from_uci(u)
        if q.is_capture(m) and i and chess.Move.from_uci(g['u'][i-1]).to_square == m.to_square and chess.Board(g['f'][i-1]).is_capture(chess.Move.from_uci(g['u'][i-1])): continue
        if w2(a['1']) - w2(a['2']) >= 10 and w2(a['1']) > 10 and w2(a['2']) < 90: K.append((g['f'][i], u))
run('Strong', K, lambda top, mine, rest: mine == top and mine - rest >= 10 and mine > 10 and rest < 90)
