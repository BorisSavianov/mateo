# The part of the eight games the first label test skipped (from half-move 49 on). One thread, table cleared before every position.
import sys, json, subprocess
from concurrent.futures import ThreadPoolExecutor
from queue import Queue
exe, net, games, out = sys.argv[1:5]; G = json.load(open(games)); B = [100_000, 200_000, 300_000, 600_000, 1_000_000, 3_000_000]; W = 8
def info(l): t = l.split(); i = t.index('score'); return dict(n=int(t[t.index('nodes') + 1]), k=t[i + 1], v=int(t[i + 2]), m=t[t.index('pv') + 1], ex='bound' not in l)
class E:
    def __init__(s):
        s.p = subprocess.Popen([exe], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
        for x in (f'setoption name EvalFile value {net}', 'setoption name Hash value 64', 'isready'): s.say(x)
        s.until('readyok')
    def say(s, x): s.p.stdin.write(x + '\n'); s.p.stdin.flush()
    def until(s, w):
        L = []
        while True:
            l = s.p.stdout.readline().strip(); L.append(l)
            if l.startswith(w): return L
pool = Queue(); [pool.put(E()) for _ in range(W)]
def one(job):
    g, i, fen = job; e = pool.get()
    try:
        e.say('ucinewgame'); e.say('isready'); e.until('readyok'); e.say('position fen ' + fen); e.say('go nodes 3000000'); L = [info(l) for l in e.until('bestmove') if ' pv ' in l and 'score' in l]; row = {}
        for b in B: c = [x for x in L if x['n'] <= b * 1.02 and x['ex']]; row[b] = c[-1] if c else (L[0] if L else None)
        return g, i, row
    finally: pool.put(e)
jobs = [(g, i, f) for g, d in enumerate(G) for i, f in enumerate(d['fens']) if i >= 49]; print(len(jobs), 'positions,', [len(d['fens']) for d in G])
with ThreadPoolExecutor(W) as x: R = list(x.map(one, jobs))
json.dump([dict(g=g, i=i, one=r) for g, i, r in R], open(out, 'w')); print('done')
while not pool.empty(): pool.get().say('quit')
