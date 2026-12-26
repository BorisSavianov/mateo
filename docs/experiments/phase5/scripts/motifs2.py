# Name the pattern behind lost or missed material, only when the squares and moves prove it
import json, sys, collections, chess, random
sys.path.insert(0, sys.argv[3]); from cands import see
VAL = {1: 1, 2: 3, 3: 3, 4: 5, 5: 9, 6: 100}; NAME = {1: 'pawn', 2: 'knight', 3: 'bishop', 4: 'rook', 5: 'queen', 6: 'king'}
R = json.load(open(sys.argv[1])); G = json.load(open(sys.argv[2]))
def mat(b, c): return sum((VAL[p.piece_type] if p.piece_type < 6 else 0) * (1 if p.color == c else -1) for p in b.piece_map().values())
def pinned_to(b, sq, c):                                                         # the enemy line piece that holds this piece in front of something worth more
    if not b.piece_at(sq) or b.piece_at(sq).color != c: return None
    for a in b.attackers(not c, sq):
        if b.piece_type_at(a) not in (3, 4, 5): continue
        ray = chess.SquareSet(chess.ray(a, sq)); x = b.copy(stack=False); x.remove_piece_at(sq)
        for t in x.attacks(a) & ray:
            if t in chess.SquareSet(chess.between(a, sq)) or t == sq: continue
            p = x.piece_at(t)
            if p and p.color == c and VAL[p.piece_type] > VAL[b.piece_type_at(sq)] and VAL[p.piece_type] > VAL[b.piece_type_at(a)]: return a, t
    return None
def targets(b, sq, them):                                                        # what a piece on this square really threatens: the king, something worth more, or something not protected
    v = VAL[b.piece_type_at(sq)]; out = []
    for t in b.attacks(sq):
        p = b.piece_at(t)
        if p and p.color == them and p.piece_type != 1 and (p.piece_type == 6 or VAL[p.piece_type] > v or not b.attackers(them, t)): out.append(t)
    return out
def pattern(fen, line, winner):
    """The side `winner` moves first in this line and wins material. Name the pattern, with its proof, or None."""
    b = chess.Board(fen); assert b.turn == winner; ms = []; x = b.copy()
    for u in line[:9]:
        m = chess.Move.from_uci(u)
        if m not in x.legal_moves: break
        ms.append(m); x.push(m)
    if not ms: return None
    x = b.copy(); bal = [0]; base = mat(b, winner)
    for m in ms: x.push(m); bal.append(mat(x, winner) - base)
    end = bal[-1] if len(ms) < 2 else min(bal[-1], bal[-2]) if len(ms) % 2 else bal[-1]
    if end < 1: return None
    first = ms[0]
    if first.promotion or any(m.promotion for m in ms[2::2]): return ('promotion', [chess.square_name(next(m for m in ms[::2] if m.promotion).to_square)])
    key = next((i for i in range(0, len(ms), 2) if bal[i + 1] >= 1 and (i + 2 >= len(bal) or bal[i + 2] >= 1) and all(v >= 1 for v in bal[i + 1:])), None)      # the capture after which the winner stays ahead
    if key is None: return ('exchanges', [])
    y = b.copy(); [y.push(m) for m in ms[:key]]; k = ms[key]; X = y.piece_at(k.to_square); Xs = k.to_square; lost = not winner
    if key == 0:
        if not b.is_capture(first): return ('exchanges', [])
        pin = X and pinned_to(b, Xs, lost)
        if X and not b.attackers(lost, Xs): return ('left unprotected', [chess.square_name(Xs), NAME[X.piece_type]])
        if X and VAL[b.piece_type_at(first.from_square)] < VAL[X.piece_type]: return ('taken by a cheaper piece', [chess.square_name(Xs), NAME[X.piece_type]])
        if see(b, Xs) >= 1: return ('attacked more often than protected', [chess.square_name(Xs)])
        d = [s for s in b.attackers(lost, Xs) if b.pin(lost, s) != chess.BB_ALL]
        if d: return ('its protector is pinned', [chess.square_name(Xs), chess.square_name(d[0])])
        return ('exchanges', [])
    p = b.copy(); mover = p.piece_type_at(first.from_square); cap0 = p.is_capture(first); D0 = p.piece_at(first.to_square); p.push(first); s = first.to_square
    if key == 2:
        T = targets(p, s, lost); who = k.from_square
        if p.is_checkmate(): return None
        if len(p.checkers()) > 1: return ('double check', [chess.square_name(q) for q in p.checkers()])
        if who == s and len(T) >= 2 and Xs in T: return ('fork', [chess.square_name(s)] + [chess.square_name(t) for t in T])
        if p.is_check() and s not in p.checkers(): return ('discovered check', [chess.square_name(first.from_square), chess.square_name(Xs)])
        if who != s and p.piece_type_at(who) in (3, 4, 5) and first.from_square in chess.SquareSet(chess.between(who, Xs)): return ('discovered attack', [chess.square_name(who), chess.square_name(Xs)])
        if who == s and p.piece_type_at(s) in (3, 4, 5) and ms[1].from_square in chess.SquareSet(chess.between(s, Xs)) and VAL[p.piece_type_at(ms[1].from_square)] >= VAL[X.piece_type]: return ('skewer', [chess.square_name(s), chess.square_name(ms[1].from_square), chess.square_name(Xs)])
        if cap0 and D0 and Xs in b.attacks(first.to_square): return ('protector removed', [chess.square_name(first.to_square), chess.square_name(Xs)])
        q = pinned_to(p, Xs, lost)
        if q and p.piece_at(Xs): return ('pin', [chess.square_name(q[0]), chess.square_name(Xs), chess.square_name(q[1])])
        X0 = p.piece_at(Xs)
        if X0 and X0.color == lost and X0.piece_type != 1 and p.attackers(winner, Xs):                      # attacked, and every square it can go to loses it too
            esc = [m for m in p.legal_moves if m.from_square == Xs]; safe = 0
            for m in esc:
                p.push(m); safe += see(p, m.to_square) < 2; p.pop()
            if not safe: return ('trapped piece', [chess.square_name(Xs), NAME[X0.piece_type]])
        if X0 and X0.color == lost and p.is_check(): return ('check wins time', [chess.square_name(s), chess.square_name(Xs)])
        if X0 and X0.color == lost and any(t != Xs for t in T): return ('two threats at once', [chess.square_name(s), chess.square_name(Xs)])
    return ('longer line', [])
if __name__ == '__main__':
    c = collections.defaultdict(collections.Counter); ex = collections.defaultdict(list); tot = collections.Counter()
    for r in R:
        if r['legal'] < 2 or r['loss'] < 5: continue
        g = G[r['g']]; i = r['i']; a, z = g['a'][i], g['a'][i + 1]; b = chess.Board(r['fen']); me = b.turn; lab = 'blunder' if r['loss'] >= 20 else 'mistake' if r['loss'] >= 10 else 'inaccuracy'; tot[lab] += 1; w = r['why']
        if 'mate in' in w: c[lab][w.rsplit(' ', 1)[0]] += 1; continue
        if z is None: c[lab]['-'] += 1; continue
        L = pattern(g['f'][i + 1], z['1']['pv'], not me) if r['mp'] <= -1 and r['mp'] < r['mb'] else None; M = pattern(r['fen'], a['1']['pv'], me) if not L and r['mb'] >= 1 and r['mb'] > r['mp'] else None
        k = ('loses: ' + L[0]) if L else ('misses: ' + M[0]) if M else ('material, not named' if r['mb'] - r['mp'] >= 1 else '-'); c[lab][k] += 1; ex[k].append((r, L or M))
    for lab in ('blunder', 'mistake', 'inaccuracy'):
        t = tot[lab]; named = sum(v for k, v in c[lab].items() if k not in ('-', 'material, not named') and 'longer line' not in k and 'exchanges' not in k); shown = sum(v for k, v in c[lab].items() if k != '-')
        print(f'\n{lab}: {t}; something to show {100*shown/t:.0f}%, with a named pattern {100*named/t:.0f}%'); print('   ' + ', '.join(f'{k} {100*v/t:.0f}%' for k, v in c[lab].most_common(26)))
    random.seed(4)
    for k in ('loses: fork', 'loses: pin', 'loses: trapped piece', 'loses: skewer', 'loses: discovered attack', 'loses: protector removed', 'loses: left unprotected', 'misses: fork', 'loses: two threats at once', 'loses: check wins time', 'loses: its protector is pinned'):
        for r, p in random.sample(ex[k], min(3, len(ex[k]))):
            g = G[r['g']]; x = chess.Board(g['f'][r['i'] + 1]) if k.startswith('loses') else chess.Board(r['fen']); pv = g['a'][r['i'] + 1]['1']['pv'] if k.startswith('loses') else g['a'][r['i']]['1']['pv']
            print(f"{k}: {p[1]} | {r['san']} then {x.variation_san([chess.Move.from_uci(u) for u in pv[:5]])} | {x.fen()}")
