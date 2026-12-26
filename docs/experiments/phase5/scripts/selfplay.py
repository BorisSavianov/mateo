# Batched self-play with the 23M model. Part 1: how often a side that is far ahead stalemates, for several weights on stalemating moves. Part 2: what each style does and what it costs in strength.
import sys, json, pickle, random, math, collections, time; sys.path.insert(0, sys.argv[1]); import torch, chess, maia
torch.set_grad_enabled(False); M = maia.Maia(sys.argv[2]).eval().to('mps'); V = {1: 1, 2: 3, 3: 3, 4: 5, 5: 9, 6: 0}
def lead(b, c): return sum(V[p.piece_type] * (1 if p.color == c else -1) for p in b.piece_map().values())
def net(tok, me, op):
    P, W = [], []
    for k in range(0, len(tok), 256):
        p, v, _ = M(torch.stack(tok[k:k + 256]).to('mps'), torch.tensor(me[k:k + 256]).to('mps').float(), torch.tensor(op[k:k + 256]).to('mps').float()); P.append(p.float().cpu()); W.append(torch.softmax(v.float(), -1).cpu())
    return torch.cat(P), torch.cat(W)
class Game:
    def __init__(s, b, hist, **k): s.b, s.h, s.k = b, hist, k; s.done = None; s.n = 0; s.log = collections.Counter()
    def tok(s): h = s.h[-8:]; return torch.cat([h[0]] * (8 - len(h)) + h, 1)
def ended(g, cap):
    b = g.b
    if b.is_checkmate(): return 'mate'
    if b.is_stalemate(): return 'stalemate'
    if b.is_insufficient_material(): return 'insufficient'
    if b.is_repetition(3): return 'repetition'
    if b.halfmove_clock >= 100: return 'fifty'
    if g.n >= cap: return 'cap'
def play(games, choose, cap=240):
    live = [g for g in games if not g.done]
    while live:
        p, v = net([g.tok() for g in live], [g.k['r'][g.b.turn] for g in live], [g.k['r'][not g.b.turn] for g in live])
        for g, l, w in zip(live, p, v):
            L = list(g.b.legal_moves); q = torch.softmax(l[[maia.index(g.b, m) for m in L]], 0).tolist(); q = choose(g, L, q); m = random.choices(L, q)[0]; g.b.push(m); g.h.append(maia.planes(g.b)); g.n += 1; g.done = ended(g, cap)
        live = [g for g in live if not g.done]
    return games
if sys.argv[3] == 'far':
    G = [g for g in pickle.load(open(sys.argv[4], 'rb')) if g['k'] == 'R' and not g['bot'] and abs(g['w'] - g['b']) <= 200 and len(g['s']) >= 20]; random.seed(11); random.shuffle(G); N = int(sys.argv[5])
    for setting, lo, hi in [x for x in ((800, 1000, 1280), (1000, 1280, 1430), (1200, 1430, 1580), (1600, 1790, 2015)) if str(x[0]) in sys.argv[6]]:
        S = []
        for g in G:
            if not lo <= (g['w'] + g['b']) / 2 < hi: continue
            b = chess.Board(); far, sg = 0, None; h = [maia.planes(b)]
            for s in g['s']:
                b.push_san(s); h = (h + [maia.planes(b)])[-8:]; d = lead(b, True); far = far + 1 if abs(d) >= 5 and sg == (d > 0) else int(abs(d) >= 5); sg = d > 0
                if far >= 6: break
            if far >= 6 and not b.is_game_over(): S.append((b.copy(), h, sg))
            if len(S) >= N: break
        for f in [float(x) for x in sys.argv[7].split()]:
            random.seed(int(f * 100) + setting); t0 = time.time()
            def choose(g, L, q):
                c = g.b.turn
                if c != g.k['side'] or lead(g.b, c) < 5: return q
                o = []
                for m, x in zip(L, q):
                    g.b.push(m); o.append(x * f if g.b.is_stalemate() else 0.0 if g.b.is_repetition(3) and f < 1 else x); g.b.pop()
                return o if sum(o) > 0 else q
            R = play([Game(b.copy(), list(h), side=sg, r={True: setting, False: setting}) for b, h, sg in S], choose); c = collections.Counter(g.done for g in R); w = sum(g.done == 'mate' and (not g.b.turn) == g.k['side'] for g in R); ms = c['mate'] + c['stalemate']
            print(f"setting {setting}, weight {f}: {len(R)} far-ahead positions, won {100*w/len(R):.0f}%, {dict(c)}; stalemate {100*c['stalemate']/ms:.1f}% of games played to mate or stalemate, {time.time()-t0:.0f} s", flush=True)
