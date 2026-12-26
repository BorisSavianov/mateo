# Do "exposed king", "weak pawn" and the like tell slips apart from good moves? Compare how often each fires on slips without lost material and on good moves that weren't the engine's choice.
import json, sys, chess
R = json.load(open(sys.argv[1])); G = json.load(open(sys.argv[2]))
def play(fen, line, n):
    b = chess.Board(fen)
    for u in line[:n]:
        m = chess.Move.from_uci(u)
        if m not in b.legal_moves: break
        b.push(m)
    return b
def shield(b, c):
    k = b.king(c); f, r = chess.square_file(k), chess.square_rank(k); d = 1 if c else -1
    if (r if c else 7 - r) > 1: return 0
    return sum(any(0 <= r + d * j <= 7 and b.piece_at(chess.square(x, r + d * j)) == chess.Piece(1, c) for j in (1, 2)) for x in range(max(0, f - 1), min(7, f + 1) + 1))
def near(b, c): k = b.king(c); return sum(bool(b.attackers(not c, s)) for s in b.attacks(k) | chess.SquareSet([k]))
def weak(b, c):
    F = [chess.square_file(s) for s in b.pieces(1, c)]; return sum(1 for f in F if f - 1 not in F and f + 1 not in F) + sum(F.count(f) - 1 for f in set(F))
def passed(b, c): return sum(not any(b.piece_at(chess.square(x, y)) == chess.Piece(1, not c) for x in range(max(0, chess.square_file(s) - 1), min(7, chess.square_file(s) + 1) + 1) for y in (range(chess.square_rank(s) + 1, 8) if c else range(0, chess.square_rank(s)))) for s in b.pieces(1, c))
def castle(b, c): return bool(b.castling_rights & (chess.BB_RANK_1 if c else chess.BB_RANK_8))
def mobile(b, c): x = b.copy(stack=False); x.turn = c; return sum(1 for m in x.pseudo_legal_moves if x.piece_type_at(m.from_square) != 1)
D = {k: [0, 0, 0] for k in ('king loses pawn cover, queen on', 'more squares around the king attacked (2+)', 'extra weak pawn', 'opponent gets a passed pawn', 'castling lost, queens on', 'pieces have 8+ fewer moves', 'any of these')}; n = [0, 0, 0]
for r in R:
    if r['legal'] < 2 or r['isbest']: continue
    g = G[r['g']]; i = r['i']; a, z = g['a'][i], g['a'][i + 1]
    if z is None: continue
    slot = 0 if r['loss'] < 2 else 2 if r['loss'] >= 10 and r.get('why') == 'no material' else 1 if r['loss'] >= 5 and r.get('why') == 'no material' else None
    if slot is None: continue
    n[slot] += 1; c = chess.Board(r['fen']).turn; p = play(r['fen'], [g['u'][i]] + z['1']['pv'], 5); q = play(r['fen'], a['1']['pv'], 5); on = bool(p.pieces(5, not c))
    f = [on and shield(p, c) < shield(q, c), on and near(p, c) >= near(q, c) + 2, weak(p, c) > weak(q, c), passed(p, not c) > passed(q, not c), on and not castle(p, c) and castle(q, c) and chess.square_file(p.king(c)) in (3, 4, 5), mobile(p, c) + 8 <= mobile(q, c)]
    for k, v in zip(D, f + [any(f)]): D[k][slot] += bool(v)
print(f'moves: good but not the engine choice {n[0]}, inaccuracies without lost material {n[1]}, mistakes and blunders without lost material {n[2]}')
for k, v in D.items(): print(f'{k:48s} ' + '   '.join(f'{100*x/m:5.1f}%' for x, m in zip(v, n)))
print()
def checks(fen, line, c, n=7):
    b = chess.Board(fen); k = 0
    for u in line[:n]:
        m = chess.Move.from_uci(u)
        if m not in b.legal_moves: break
        b.push(m); k += b.is_check() and b.turn == c
    return k
E = {k: [0, 0, 0] for k in ('cover lost and 2+ more squares attacked', 'cover lost and a check follows', '2+ more squares attacked and a check follows', 'cover lost by this very move, and a check or 2+ squares', 'two checks follow that the best line avoids', 'extra weak pawn by this very move, still weak later', 'pieces 8+ fewer moves and king in the centre')}
def after(r, u): b = chess.Board(r['fen']); b.push(chess.Move.from_uci(u)); return b
for r in R:
    if r['legal'] < 2 or r['isbest']: continue
    g = G[r['g']]; i = r['i']; a, z = g['a'][i], g['a'][i + 1]
    if z is None: continue
    slot = 0 if r['loss'] < 2 else 2 if r['loss'] >= 10 and r.get('why') == 'no material' else 1 if r['loss'] >= 5 and r.get('why') == 'no material' else None
    if slot is None: continue
    s = chess.Board(r['fen']); c = s.turn; L1 = [g['u'][i]] + z['1']['pv']; L2 = a['1']['pv']; p = play(r['fen'], L1, 5); q = play(r['fen'], L2, 5); on = bool(p.pieces(5, not c)); lost = on and shield(p, c) < shield(q, c); att = on and near(p, c) >= near(q, c) + 2; ch1, ch2 = checks(r['fen'], L1, c), checks(r['fen'], L2, c); one = after(r, g['u'][i])
    f = [lost and att, lost and ch1 > ch2, att and ch1 > ch2, on and shield(one, c) < shield(s, c) and (att or ch1 > ch2), ch1 >= ch2 + 2, weak(one, c) > weak(s, c) and weak(p, c) > weak(q, c), mobile(p, c) + 8 <= mobile(q, c) and chess.square_file(p.king(c)) in (3, 4) and on]
    for k, v in zip(E, f): E[k][slot] += bool(v)
for k, v in E.items(): print(f'{k:58s} ' + '   '.join(f'{100*x/m:5.1f}%' for x, m in zip(v, n)))
