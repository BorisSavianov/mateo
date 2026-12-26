# The app's opponent (Maia-3 23M, with the rule for won games) against the larger Maia-3 79M of the public bots, both at the same setting, both drawing moves by chance.
import sys; sys.path.insert(0, sys.argv[1]); import torch, chess, maia, math, random, time, json
torch.set_grad_enabled(False); a, b, games, out = sys.argv[3], sys.argv[4], int(sys.argv[5]), sys.argv[6]; settings = [int(x) for x in sys.argv[7].split(',')]
M = {z: maia.Maia(f'{sys.argv[2]}/maia3-{z}.pt').eval().to('mps').half() for z in {a, b}}
V = {chess.PAWN: 1, chess.KNIGHT: 3, chess.BISHOP: 3, chess.ROOK: 5, chess.QUEEN: 9, chess.KING: 0}
def ahead(bd): s = sum(V[p.piece_type] * (1 if p.color == bd.turn else -1) for p in bd.piece_map().values()); return s >= 5
def draw(bd, l, mv, rule):
    q = torch.softmax(l, 0).tolist()
    if rule and ahead(bd):
        w = list(q)
        for i, m in enumerate(mv):
            bd.push(m)
            if bd.is_stalemate(): w[i] *= .25
            elif bd.is_repetition(3): w[i] = 0
            bd.pop()
        if sum(w) > 0: q = w
    return random.choices(mv, q)[0]
for S in settings:
    random.seed(S); torch.manual_seed(S); t0 = time.time(); G = [dict(b=chess.Board(), a=(i % 2 == 0)) for i in range(games)]; done = []
    for g in G: g['h'] = [maia.planes(g['b'])]
    while G:
        for who, rule in ((True, True), (False, False)):
            mine = [g for g in G if (g['b'].turn == g['a']) == who]; z = a if who else b
            if not mine: continue
            tk = torch.stack([torch.cat([g['h'][0]] * (8 - len(g['h'])) + g['h'], 1) for g in mine]).half().to('mps'); e = torch.full((len(mine),), float(S), device='mps').half()
            p = torch.cat([M[z](tk[i:i + 256], e[i:i + 256], e[i:i + 256])[0].float() for i in range(0, len(mine), 256)]).cpu()
            for g, l in zip(mine, p):
                bd = g['b']; mv = list(bd.legal_moves); ix = torch.tensor([maia.index(bd, m) for m in mv]); bd.push(draw(bd, l[ix], mv, rule)); g['h'] = (g['h'] + [maia.planes(bd)])[-8:]
                o = bd.outcome(claim_draw=False); rep = o is None and bd.halfmove_clock >= 8 and bd.is_repetition(3); fifty = o is None and bd.halfmove_clock >= 100; long = o is None and len(bd.move_stack) >= 400
                if o or rep or fifty or long: done.append((.5 if o is None or o.winner is None else float((o.winner == chess.WHITE) == g['a']), len(bd.move_stack), 'long' if long else 'rep' if rep else 'fifty' if fifty else o.termination.name)); g['end'] = 1
            G = [g for g in G if 'end' not in g]
    n = len(done); s = sum(x for x, *_ in done) / n; se = math.sqrt(sum((x - s) ** 2 for x, *_ in done) / n / n); elo = -400 * math.log10(1 / s - 1); err = 1.96 * se * 400 / math.log(10) / (s * (1 - s)); r = {}
    for _, _, w in done: r[w] = r.get(w, 0) + 1
    print(f'{S}: {a} against {b}, {n} games, scores {100*s:.1f}% = {elo:+.0f} ± {err:.0f} (95%), average {sum(l for _, l, _ in done)/n/2:.0f} moves, {r}, {time.time()-t0:.0f} s', flush=True)
    with open(out, 'a') as f: f.write(json.dumps(dict(setting=S, a=a, b=b, games=n, score=s, elo=elo, err95=err, ends=r)) + '\n')
