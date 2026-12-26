# How often would each label rule fire on 120 real rapid games (Stockfish 19, 400k nodes, 2 lines; Maia-3 23M for how likely a player of that level is to play a move)?
import json, sys, math, collections, chess
G = json.load(open(sys.argv[1])); VAL = {1: 1, 2: 3, 3: 3, 4: 5, 5: 9, 6: 0}
def wc(e): return (100.0 if e['v'] > 0 else 0.0) if e['k'] == 'mate' else 50 + 50 * (2 / (1 + math.exp(-0.00368208 * e['v'])) - 1)
def mat(b, c): return sum(VAL[p.piece_type] * (1 if p.color == c else -1) for p in b.piece_map().values())
R = []
for gi, g in enumerate(G):
    n = len(g['u']); prev = None
    for i in range(n):
        a, z = g['a'][i], g['a'][i + 1]; b = chess.Board(g['f'][i]); c = b.turn; m = chess.Move.from_uci(g['u'][i]); one = a['1']; two = a.get('2'); after = chess.Board(g['f'][i + 1])
        before = wc(one); aft = (100.0 if after.is_checkmate() else 50.0) if z is None else 100 - wc(z['1']); L = list(b.legal_moves)
        r = dict(g=gi, i=i, me=g['w'] if c else g['b'], legal=len(L), san=b.san(m), best=b.san(chess.Move.from_uci(one['pv'][0])), isbest=one['pv'][0] == g['u'][i], before=before, after=aft, second=wc(two) if two else None, p=g['p'][i].get(g['u'][i], 0), pbest=g['p'][i].get(one['pv'][0], 0), ptop=max(g['p'][i].values()),
                 mate_before=one['v'] if one['k'] == 'mate' else None, mate_after=(z['1']['v'] if z and z['1']['k'] == 'mate' else None), fen=g['f'][i], check=b.is_check(), promo=bool(m.promotion), cap=b.is_capture(m), first=n)
        r['loss'] = 0.0 if r['isbest'] else max(0.0, before - aft); r['prevloss'] = prev; prev = r['loss']
        r['recap'] = r['cap'] and i > 0 and chess.Move.from_uci(g['u'][i - 1]).to_square == m.to_square and chess.Board(g['f'][i - 1]).is_capture(chess.Move.from_uci(g['u'][i - 1]))
        # material really given: play the move, then the engine's reply line; the lowest material balance after an opponent's reply, compared with before the move, staying down two half-moves later
        x = b.copy(); m0 = mat(b, c); x.push(m); bal = []; line = z['1']['pv'] if z else []
        for u in line[:8]:
            mv = chess.Move.from_uci(u)
            if mv not in x.legal_moves: break
            x.push(mv); bal.append(mat(x, c) - m0)
        r['bal'] = bal; r['line'] = line[:8]; r['endmate'] = x.is_checkmate(); R.append(r)
json.dump(R, open(sys.argv[2], 'w')); N = len(R); print(N, 'moves', len(G), 'games;', sum(r['isbest'] for r in R), 'engine choice')
for lim in ((5, 10, 15), (5, 10, 20)):
    c = collections.Counter('blunder' if r['loss'] >= lim[2] else 'mistake' if r['loss'] >= lim[1] else 'inaccuracy' if r['loss'] >= lim[0] else 'ok' for r in R if r['legal'] > 1); print(lim, {k: round(v / 240, 2) for k, v in c.items()}, 'per player and game')
