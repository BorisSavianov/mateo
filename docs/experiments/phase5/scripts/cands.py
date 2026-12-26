# Many more games: use Lichess's own scores to find moves that could be sacrifices, so that Stockfish only has to look at those positions
import pickle, json, sys, random, math, chess
from multiprocessing import Pool
VAL = {1: 1, 2: 3, 3: 3, 4: 5, 5: 9, 6: 100}
def wc(e):
    if e is None: return None
    if e.startswith('#'): return 0.0 if e[1] == '-' else 100.0
    return 50 + 50 * (2 / (1 + math.exp(-0.368208 * float(e))) - 1)
def see(b, sq):                                                                  # what the side to move wins by taking on this square, both sides free to stop
    best = 0
    L = [m for m in b.legal_moves if m.to_square == sq and b.is_capture(m)]
    if not L: return 0
    m = min(L, key=lambda m: VAL[b.piece_type_at(m.from_square)]); v = VAL[b.piece_type_at(sq)] if b.piece_type_at(sq) else 1
    b.push(m); s = v - see(b, sq); b.pop(); return max(0, s)
def one(g):
    b = chess.Board(); out = []; W = [wc('0.2')] + [wc(e) for e in g['e']]; prev = None
    for i, s in enumerate(g['s']):
        try: m = b.parse_san(s)
        except ValueError: return []                                             # a few games were read wrongly from the file
        c = b.turn; got = 0 if not b.is_capture(m) else VAL[b.piece_type_at(m.to_square) or 1]; f = b.fen(); n = b.legal_moves.count(); chk = b.is_check()
        rec = prev is not None and b.is_capture(m) and prev == m.to_square; prev = m.to_square if b.is_capture(m) else None; b.push(m)
        if i + 1 >= len(W) or W[i] is None or W[i + 1] is None: continue
        A, Z = (W[i], W[i + 1]) if c else (100 - W[i], 100 - W[i + 1])
        if A - Z < 4 and Z >= 48 and n > 1 and not m.promotion and not rec and not b.is_checkmate():
            t = {x.to_square for x in b.legal_moves if b.is_capture(x) and b.piece_type_at(x.to_square) not in (None, 1)}; x = max([see(b, q) for q in t], default=0)
            if x - got >= 2: out.append(dict(id=g['id'], i=i, u=m.uci(), san=s, f=f, z=b.fen(), chk=chk, me=g['w'] if c else g['b'], op=g['b'] if c else g['w'], A=A, Z=Z, risk=x - got))
    return out
if __name__ == '__main__':
    G = [g for g in pickle.load(open(sys.argv[1], 'rb')) if g['e'] and not g['bot'] and 30 <= len(g['s']) <= 160 and abs(g['w'] - g['b']) <= 200 and g['k'] == 'R' and 1280 <= (g['w'] + g['b']) / 2 < 1580]
    G = [g for g in G if 'eval' not in g['s']]; random.seed(5); random.shuffle(G)
    with Pool(7) as P: C = [c for x in P.map(one, G, chunksize=20) for c in x]
    json.dump(C, open(sys.argv[2], 'w')); print(len(G), 'games', sum(len(g['s']) for g in G), 'moves;', len(C), 'moves that leave at least two points to be taken and look sound on Lichess scores')
