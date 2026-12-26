# Stockfish over every position of a sample of real games: best move, second best, and both lines. One thread each, table cleared before every position.
import sys, json, subprocess, pickle, random, chess, time
from concurrent.futures import ThreadPoolExecutor
from queue import Queue
exe, net, src, out, per, nodes, W = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], int(sys.argv[5]), int(sys.argv[6]), int(sys.argv[7])
G = [g for g in pickle.load(open(src, 'rb')) if g['e'] and not g['bot'] and 40 <= len(g['s']) <= 130 and abs(g['w'] - g['b']) <= 100 and g['k'] == 'R' and g['t'] in ('Normal', 'Time forfeit')]
random.seed(17); random.shuffle(G); S = []
for lo, hi in ((1280, 1430), (1430, 1580)): S += [g for g in G if lo <= (g['w'] + g['b']) / 2 < hi][:per]
def info(l):
    t = l.split(); i = t.index('score'); return int(t[t.index('multipv') + 1]), dict(k=t[i + 1], v=int(t[i + 2]), pv=t[t.index('pv') + 1:][:12], n=int(t[t.index('nodes') + 1]), d=int(t[t.index('depth') + 1])), 'bound' not in l
class E:
    def __init__(s):
        s.p = subprocess.Popen([exe], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
        for x in (f'setoption name EvalFile value {net}', 'setoption name Hash value 32', 'setoption name MultiPV value 2', 'isready'): s.say(x)
        s.until('readyok')
    def say(s, x): s.p.stdin.write(x + '\n'); s.p.stdin.flush()
    def until(s, w):
        L = []
        while True:
            l = s.p.stdout.readline().strip(); L.append(l)
            if l.startswith(w): return L
pool = Queue(); [pool.put(E()) for _ in range(W)]
def one(job):
    gi, i, fen = job; e = pool.get()
    try:
        e.say('ucinewgame'); e.say('isready'); e.until('readyok'); e.say('position fen ' + fen); e.say(f'go nodes {nodes}'); r = {}
        for l in e.until('bestmove'):
            if ' pv ' in l and ' score ' in l:
                m, d, ok = info(l)
                if ok or m not in r: r[m] = d
        return gi, i, r
    finally: pool.put(e)
jobs = []
for gi, g in enumerate(S):
    b = chess.Board(); g['u'], g['f'] = [], [b.fen()]
    for s in g['s']: m = b.push_san(s); g['u'].append(m.uci()); g['f'].append(b.fen())
    jobs += [(gi, i, f) for i, f in enumerate(g['f']) if not chess.Board(f).is_game_over()]
t0 = time.time(); print(len(S), 'games', len(jobs), 'positions', flush=True)
for g in S: g['a'] = [None] * len(g['f'])
with ThreadPoolExecutor(W) as x:
    for n, (gi, i, r) in enumerate(x.map(one, jobs)):
        S[gi]['a'][i] = r
        if n % 1000 == 999: print(n + 1, f'{time.time()-t0:.0f} s', flush=True)
json.dump(S, open(out, 'w')); print('done', f'{time.time()-t0:.0f} s')
while not pool.empty(): pool.get().say('quit')
