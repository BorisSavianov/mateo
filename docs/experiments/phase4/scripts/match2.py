# Plays many games at once between two settings of Maia-3 and reports the rating gap it shows.
import sys; sys.path.insert(0, sys.argv[1]); import torch, chess, maia, math, random, time
torch.set_grad_enabled(False); size, spec, games, seed = sys.argv[3], sys.argv[4], int(sys.argv[5]), int(sys.argv[6]); random.seed(seed); torch.manual_seed(seed)
def side(s): e, t, p = s.split('/'); return float(e), float(t), float(p)
A, B = map(side, spec.split(',')); dev = 'mps' if torch.backends.mps.is_available() else 'cpu'; M = [maia.Maia(f'{sys.argv[2]}/maia3-{z}.pt').eval().to(dev) for z in size.split('+')]
G = [dict(b=chess.Board(), h=[], a=(i % 2 == 0)) for i in range(games)]; done = []; t0 = time.time()
for g in G: g['h'] = [maia.planes(g['b'])]
while G:
    toks = torch.stack([torch.cat([g['h'][0]] * (8 - len(g['h'])) + g['h'], 1) for g in G]); st = [(A, B) if (g['b'].turn == g['a']) else (B, A) for g in G]
    me, op = torch.tensor([s[0][0] for s in st]).to(dev), torch.tensor([s[1][0] for s in st]).to(dev); toks = toks.to(dev)
    who = [0 if (g['b'].turn == g['a']) else 1 for g in G]; pa = M[0](toks, me, op)[0].float().cpu(); pb = M[1](toks, me, op)[0].float().cpu(); p = torch.stack([pa[i] if w == 0 else pb[i] for i, w in enumerate(who)])
    for i, g in enumerate(G):
        b = g['b']; mv = list(b.legal_moves); ix = torch.tensor([maia.index(b, x) for x in mv]); _, t, top = st[i][0]; l = p[i][ix]
        if t <= 0: k = int(l.argmax())
        else:
            q = torch.softmax(l / t, 0)
            if top < 1: s, o = q.sort(descending=True); keep = (s.cumsum(0) - s) < top; q = torch.zeros_like(q); q[o[keep]] = s[keep]
            k = int(torch.multinomial(q, 1))
        b.push(mv[k]); g['h'] = (g['h'] + [maia.planes(b)])[-8:]
    rest = []
    for g in G:
        b = g['b']; o = b.outcome(claim_draw=len(b.move_stack) > 20 and b.halfmove_clock >= 8)
        if o is None and len(b.move_stack) >= 300: done.append((.5, len(b.move_stack))); continue
        if o is None: rest.append(g); continue
        done.append((.5 if o.winner is None else float((o.winner == chess.WHITE) == g['a']), len(b.move_stack)))
    G = rest
n = len(done); s = sum(x for x, _ in done) / n; var = sum((x - s) ** 2 for x, _ in done) / n; se = math.sqrt(var / n); s_ = min(max(s, .5 / n), 1 - .5 / n); elo = -400 * math.log10(1 / s_ - 1); err = se * 400 / math.log(10) / (s_ * (1 - s_))
print(f'{size} A={spec.split(",")[0]:12s} B={spec.split(",")[1]:12s} {n} games, A scores {100*s:5.1f}%  = {elo:+5.0f} ± {err:3.0f} rating points (label gap {A[0]-B[0]:+.0f}), draws {sum(x==.5 for x,_ in done)}, avg {sum(l for _,l in done)/n/2:.0f} moves, {time.time()-t0:.0f} s', flush=True)
