# Stockfish on the position before (two lines) and after (one line) every candidate move
import sys, json, subprocess, chess, time
from concurrent.futures import ThreadPoolExecutor
from queue import Queue
exe, net, src, out, nodes, W = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], int(sys.argv[5]), int(sys.argv[6]); C = json.load(open(src))
class E:
    def __init__(s):
        s.p = subprocess.Popen([exe], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
        for x in (f'setoption name EvalFile value {net}', 'setoption name Hash value 32', 'isready'): s.say(x)
        s.until('readyok')
    def say(s, x): s.p.stdin.write(x + '\n'); s.p.stdin.flush()
    def until(s, w):
        L = []
        while True:
            l = s.p.stdout.readline().strip(); L.append(l)
            if l.startswith(w): return L
pool = Queue(); [pool.put(E()) for _ in range(W)]
def go(e, fen, k):
    e.say(f'setoption name MultiPV value {k}'); e.say('ucinewgame'); e.say('isready'); e.until('readyok'); e.say('position fen ' + fen); e.say(f'go nodes {nodes}'); r = {}
    for l in e.until('bestmove'):
        if ' pv ' in l and ' score ' in l:
            t = l.split(); i = t.index('score'); m = int(t[t.index('multipv') + 1]) if 'multipv' in t else 1
            if 'bound' not in l or m not in r: r[m] = dict(k=t[i + 1], v=int(t[i + 2]), pv=t[t.index('pv') + 1:][:12])
    return r
def one(j):
    e = pool.get()
    try: C[j]['a'] = go(e, C[j]['f'], 2); C[j]['b'] = go(e, C[j]['z'], 1)
    finally: pool.put(e)
t0 = time.time()
with ThreadPoolExecutor(W) as x: list(x.map(one, range(len(C))))
json.dump(C, open(out, 'w')); print(len(C), 'candidates', f'{time.time()-t0:.0f} s')
