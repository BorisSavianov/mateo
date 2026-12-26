# What do the styles do, and what do they cost? Each style plays the natural version at the same setting; every pair of games starts with the same four half-moves and swaps colours.
import sys, json, math, collections, time, random, subprocess; sys.path.insert(0, sys.argv[1]); import torch, chess, maia
from concurrent.futures import ThreadPoolExecutor
from queue import Queue
torch.set_grad_enabled(False); M = maia.Maia(sys.argv[2]).eval().to('mps'); V = {1: 1, 2: 3, 3: 3, 4: 5, 5: 9, 6: 0}
style, setting, pairs, power, seed = sys.argv[3], int(sys.argv[4]), int(sys.argv[5]), float(sys.argv[6]), int(sys.argv[7]); random.seed(seed)
def lead(b, c): return sum(V[p.piece_type] * (1 if p.color == c else -1) for p in b.piece_map().values())
def net(tok, me, op):
    P, W = [], []
    for k in range(0, len(tok), 256):
        p, v, _ = M(torch.stack(tok[k:k + 256]).to('mps'), torch.tensor(me[k:k + 256]).to('mps').float(), torch.tensor(op[k:k + 256]).to('mps').float()); P.append(p.float().cpu()); W.append(torch.softmax(v.float(), -1).cpu())
    return torch.cat(P), torch.cat(W)
def tok(h): h = h[-8:]; return torch.cat([h[0]] * (8 - len(h)) + h, 1)
def ring(b, c): k = b.king(c); return b.attacks(k) | chess.SquareSet([k])
def aim(b, c):                                                                   # how many times this side's pieces and pawns hit the squares around the enemy king
    r = ring(b, not c); return sum(len(b.attacks(s) & r) for s in chess.SquareSet(b.occupied_co[c]))
def cover(b, c):
    k = b.king(c); f, r = chess.square_file(k), chess.square_rank(k); d = 1 if c else -1
    return sum(any(0 <= r + d * j <= 7 and b.piece_at(chess.square(x, r + d * j)) == chess.Piece(1, c) for j in (1, 2)) for x in range(max(0, f - 1), min(7, f + 1) + 1)) if (r if c else 7 - r) <= 1 else 0
def even(b, m): p = b.piece_type_at(m.to_square); return b.is_capture(m) and p and p > 1 and abs(V[p] - V[b.piece_type_at(m.from_square)]) <= 0 and bool(b.attackers(not b.turn, m.to_square))      # a trade of equal pieces
def points(b, m):                                                                # how much a move is in this style, 0 to 2 or below 0
    c = b.turn
    if style == 'aggressive':
        a0 = aim(b, c); t = even(b, m); q = b.piece_type_at(m.from_square); b.push(m); a = aim(b, c); chk = b.is_check(); b.pop()
        return (1 if chk else 0) + max(-1, min(1, (a - a0) / 3)) - (1 if t and q == 5 else .5 if t else 0)
    if style == 'solid':
        t = even(b, m); s0 = cover(b, c); cas = b.is_castling(m); a0 = aim(b, not c); b.push(m); s = cover(b, c); a = aim(b, not c); b.pop(); return (1 if t else 0) + (1.5 if cas else 0) + .7 * (s - s0 if not cas else 0) + max(-1, min(1, (a0 - a) / 3))
    return 0
def shift(g, L, q):
    top = max(q); o = []
    for m, x in zip(L, q): o.append(x * math.exp(power * points(g['b'], m)) if x >= .03 and x >= .1 * top else x)          # only moves a player of this level would think of
    return o
class E:
    def __init__(s):
        s.p = subprocess.Popen([sys.argv[8]], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
        for x in (f'setoption name EvalFile value {sys.argv[9]}', 'setoption name Hash value 16', 'isready'): s.say(x)
        s.until('readyok')
    def say(s, x): s.p.stdin.write(x + '\n'); s.p.stdin.flush()
    def until(s, w):
        while True:
            l = s.p.stdout.readline().strip()
            if ' score ' in l and 'bound' not in l: s.last = l
            if l.startswith(w): return l
    def score(s, fen, nodes=4000):                                               # winning chance of the side to move
        b = chess.Board(fen)
        if b.is_checkmate(): return 0.0
        if b.is_game_over(): return 50.0
        s.say('position fen ' + fen); s.say(f'go nodes {nodes}'); s.until('bestmove'); t = s.last.split(); i = t.index('score'); v = int(t[i + 2]); return (100.0 if v > 0 else 0.0) if t[i + 1] == 'mate' else 50 + 50 * (2 / (1 + math.exp(-0.00368208 * v)) - 1)
pool = None
if style == 'tricky': pool = Queue(); [pool.put(E()) for _ in range(6)]
def score(f):
    e = pool.get()
    try: return e.score(f)
    finally: pool.put(e)
def tricky(J):
    if not J: return []
    #                                                                 # J: list of (game, legal moves, chances). Favour sound moves whose most natural answer is a mistake
    C = []
    for g, L, q in J:
        top = max(q); C += [(g, i, m) for i, (m, x) in enumerate(zip(L, q)) if x >= .03 and x >= .1 * top]
    B = []
    for g, i, m in C: b = g['b'].copy(stack=False); b.push(m); B.append((g, i, b, (g['h'] + [maia.planes(b)])[-8:]))
    A = [x for x in B if not x[2].is_game_over()]
    if not A: return [list(q) for _, _, q in J]                                    # every candidate ends the game
    p, _ = net([tok(x[3]) for x in A], [setting] * len(A), [setting] * len(A)); fens = [x[2].fen() for x in A]; ans = []
    for (g, i, b, h), l in zip(A, p): R = list(b.legal_moves); r = R[int(torch.argmax(l[[maia.index(b, y) for y in R]]))]; z = b.copy(stack=False); z.push(r); ans.append(z.fen())
    with ThreadPoolExecutor(6) as x: now = [100 - v for v in x.map(score, fens)]; then = list(x.map(score, ans))
    S = collections.defaultdict(dict)
    for (g, i, b, h), a, z in zip(A, now, then): S[id(g)][i] = (a, z)
    out = []
    for g, L, q in J:
        s = S[id(g)]; best = max((a for a, _ in s.values()), default=0); o = list(q)
        for i, (a, z) in s.items():
            if a >= best - 6: o[i] = q[i] * math.exp(power * max(0, min(1, (z - a) / 15)))
        out.append(o)
    return out
G = []
for k in range(pairs):
    for swap in (0, 1): b = chess.Board(); G.append(dict(b=b, h=[maia.planes(b)], side=bool(swap), pair=k, open=[], done=None, n=0, st={True: collections.Counter(), False: collections.Counter()}))
t0 = time.time()
while True:
    live = [g for g in G if not g['done']]
    if not live: break
    p, v = net([tok(g['h']) for g in live], [setting] * len(live), [setting] * len(live)); J = []
    for g, l in zip(live, p): L = list(g['b'].legal_moves); q = torch.softmax(l[[maia.index(g['b'], m) for m in L]], 0).tolist(); J.append((g, L, q))
    T = {id(j[0]): o for j, o in zip([j for j in J if j[0]['b'].turn == j[0]['side'] and j[0]['n'] >= 4], tricky([j for j in J if j[0]['b'].turn == j[0]['side'] and j[0]['n'] >= 4]))} if style == 'tricky' else {}
    for g, L, q in J:
        b = g['b']; c = b.turn; mine = c == g['side'] and g['n'] >= 4
        if g['n'] < 4 and g['side']: m = G[2 * g['pair']]['open'][g['n']]          # the second game of a pair repeats the opening of the first
        else:
            if mine and style not in ('natural',): q = T[id(g)] if style == 'tricky' else shift(g, L, q)
            if lead(b, c) >= 5:
                o = []
                for m, x in zip(L, q): b.push(m); o.append(x * .25 if b.is_stalemate() else 0 if b.is_repetition(3) else x); b.pop()
                q = o if sum(o) > 0 else q
            m = random.choices(L, q)[0]
        if g['n'] < 4: g['open'].append(m)
        s = g['st'][c]; s['moves'] += 1; s['captures'] += b.is_capture(m); s['trades'] += bool(even(b, m)); s['castled'] += b.is_castling(m); b.push(m); s['checks'] += b.is_check(); s['aim'] += aim(b, c); g['h'] = (g['h'] + [maia.planes(b)])[-8:]; g['n'] += 1
        if g['n'] == 40: g['q20'] = bool(b.queens & b.occupied_co[True]) and bool(b.queens & b.occupied_co[False])
        g['done'] = '1' if b.is_checkmate() else '=' if b.is_stalemate() or b.is_insufficient_material() or b.is_repetition(3) or b.halfmove_clock >= 100 or g['n'] >= 240 else None
S = [1.0 if g['done'] == '1' and (not g['b'].turn) == g['side'] else 0.5 if g['done'] == '=' else 0.0 for g in G]; P = [(S[2 * k] + S[2 * k + 1]) / 2 for k in range(pairs)]; m = sum(P) / pairs; sd = math.sqrt(sum((x - m) ** 2 for x in P) / (pairs - 1) / pairs); elo = lambda s: -400 * math.log10(1 / min(max(s, .001), .999) - 1)
A, N = collections.Counter(), collections.Counter()
for g in G: A.update(g['st'][g['side']]); N.update(g['st'][not g['side']])
r = lambda C, k: C[k] / C['moves']; print(f"{style} power {power} setting {setting}: {2*pairs} games, score {100*m:.1f}% = {elo(m):+.0f} ({elo(m-2*sd):+.0f} to {elo(m+2*sd):+.0f}) | per 100 moves, style against natural: checks {100*r(A,'checks'):.1f}/{100*r(N,'checks'):.1f}, captures {100*r(A,'captures'):.1f}/{100*r(N,'captures'):.1f}, equal trades {100*r(A,'trades'):.1f}/{100*r(N,'trades'):.1f}, hits near the king {r(A,'aim'):.1f}/{r(N,'aim'):.1f} | castled {A['castled']/len(G)*100:.0f}%/{N['castled']/len(G)*100:.0f}% | length {sum(g['n'] for g in G)/len(G)/2:.0f} moves, queens on at move 20: {100*sum(g.get('q20', False) for g in G)/max(1,sum('q20' in g for g in G)):.0f}% | {time.time()-t0:.0f} s", flush=True)
