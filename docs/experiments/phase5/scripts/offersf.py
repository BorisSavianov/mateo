# How good was the position for the player who was offered a draw? Stockfish and Maia-3 both answer
import json, sys, math, collections
sys.path.insert(0, sys.argv[1]); import torch, chess, maia, subprocess
from concurrent.futures import ThreadPoolExecutor
from queue import Queue
O = json.load(open(sys.argv[3])); exe, net, W = sys.argv[4], sys.argv[5], 6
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
def one(o):
    b = chess.Board(o['f'])
    if b.is_game_over(): o['cp'] = 0; return
    e = pool.get()
    try:
        e.say('ucinewgame'); e.say('position fen ' + o['f']); e.say('go nodes 150000'); t = [l for l in e.until('bestmove') if ' score ' in l and 'bound' not in l][-1].split(); i = t.index('score')
        v = int(t[i + 2]) if t[i + 1] == 'cp' else (10000 if int(t[i + 2]) > 0 else -10000); o['cp'] = v if b.turn == (o['c'] == 'b') else -v      # from the side of the player who was asked
    finally: pool.put(e)
with ThreadPoolExecutor(W) as x: list(x.map(one, O))
torch.set_grad_enabled(False); m = maia.Maia(sys.argv[2]).eval().to('mps'); P = [(1000, 860), (1280, 1080), (1430, 1230), (1580, 1380), (1790, 1620), (2015, 1880)]
def blitz(r):
    for (a, x), (b, y) in zip(P, P[1:]):
        if r <= b: return x + (r - a) * (y - x) / (b - a)
    return P[-1][1] + (r - 2015)
for k in range(0, len(O), 256):
    B = O[k:k + 256]; bs = [chess.Board(o['f']) for o in B]; asked_moves = [b.turn == (o['c'] == 'b') for b, o in zip(bs, B)]; bl = lambda o, r: r if o['k'] == 'B' else blitz(r)
    p, v, _ = m(torch.stack([torch.cat([maia.planes(b)] * 8, 1) for b in bs]).to('mps'), torch.tensor([bl(o, o['op'] if a else o['me']) for o, a in zip(B, asked_moves)]).to('mps').float(), torch.tensor([bl(o, o['me'] if a else o['op']) for o, a in zip(B, asked_moves)]).to('mps').float())
    for o, a, w in zip(B, asked_moves, torch.softmax(v.float(), -1).cpu().tolist()): s = w[2] + .5 * w[1]; o['maia'] = round(100 * (s if a else 1 - s), 1); o['pd'] = round(100 * w[1], 1)
json.dump(O, open(sys.argv[3].replace('.json', '2.json'), 'w'))
def wc(cp): return 50 + 50 * (2 / (1 + math.exp(-0.00368208 * max(-1000, min(1000, cp)))) - 1)
for name, S in (('all offers, ratings 1000-1790', [o for o in O if 1000 <= (o['me'] + o['op']) / 2 < 1790]), ('all offers, all ratings', O)):
    print(name, len(S))
    for f, lab in ((lambda o: wc(o['cp']), 'Stockfish chance of the player asked'), (lambda o: o['maia'], 'Maia-3 expected score of the player asked')):
        print('  ' + lab)
        for lo, hi in ((0, 20), (20, 40), (40, 47), (47, 53), (53, 60), (60, 80), (80, 101)):
            T = [o for o in S if lo <= f(o) < hi]
            if T: print(f'     {lo}-{hi}: {len(T)} offers, accepted {100*sum(o["acc"] for o in T)/len(T):.0f}%;  with 12 pieces or fewer: {len([o for o in T if o["pieces"] <= 12])}, accepted {100*sum(o["acc"] for o in T if o["pieces"] <= 12)/max(1,len([o for o in T if o["pieces"] <= 12])):.0f}%')
