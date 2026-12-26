# For every slip in 120 real games: is there something on the board that proves why it was wrong? Mate, lost material, a missed win of material, and the pattern behind it.
import json, sys, collections, chess
sys.path.insert(0, sys.argv[3]); from cands import see, VAL as V100
R = json.load(open(sys.argv[1])); G = json.load(open(sys.argv[2])); VAL = {1: 1, 2: 3, 3: 3, 4: 5, 5: 9, 6: 0}
def mat(b, c): return sum(VAL[p.piece_type] * (1 if p.color == c else -1) for p in b.piece_map().values())
def quiet(b):                                                                    # the side to move can win nothing by taking, nobody is in check
    return not b.is_check() and max([see(b, q) for q in {m.to_square for m in b.legal_moves if b.is_capture(m)}], default=0) <= 0
def settle(fen, line, c, top=10):                                                # material balance once the exchanges in this line are over, and when it first got there
    b = chess.Board(fen); base = mat(b, c); out = None; hist = [0]
    for i, u in enumerate(line[:top]):
        m = chess.Move.from_uci(u)
        if m not in b.legal_moves: break
        b.push(m); hist.append(mat(b, c) - base)
        if b.is_checkmate(): return hist[-1], i + 1, True
        if i >= 1 and quiet(b): out = (hist[-1], i + 1)
    if out is None: out = (hist[-1], len(hist) - 1)
    first = next((i for i in range(1, len(hist)) if hist[i] == out[0] and all(h <= out[0] for h in hist[i:out[1] + 1]) or hist[i] < 0 and out[0] < 0), out[1]); return out[0], first, False
c = collections.Counter(); by = collections.defaultdict(collections.Counter); ex = collections.defaultdict(list); n = 0
for r in R:
    if r['legal'] < 2 or r['loss'] < 5: continue
    g = G[r['g']]; i = r['i']; a, z = g['a'][i], g['a'][i + 1]; b = chess.Board(r['fen']); me = b.turn; lab = 'blunder' if r['loss'] >= 20 else 'mistake' if r['loss'] >= 10 else 'inaccuracy'; n += 1
    mb = a['1']['k'] == 'mate' and a['1']['v'] > 0; ma = z is not None and z['1']['k'] == 'mate' and z['1']['v'] > 0
    if ma: k = 'allows mate in ' + ('1-3' if z['1']['v'] <= 3 else '4-6' if z['1']['v'] <= 6 else '7+')
    elif mb: k = 'misses mate in ' + ('1-3' if a['1']['v'] <= 3 else '4-6' if a['1']['v'] <= 6 else '7+')
    else:
        best, fb, _ = settle(r['fen'], a['1']['pv'], me); played, fp, _ = settle(r['fen'], [g['u'][i]] + (z['1']['pv'] if z else []), me); r['mb'], r['mp'], r['fp'], r['fb'] = best, played, fp, fb; d = best - played
        if z is None: k = 'other'
        elif d >= 2 and played <= -2: k = 'loses a piece or more' if d >= 3 else 'loses the exchange or two pawns'
        elif d >= 2 and best >= 2: k = 'misses winning a piece or more' if d >= 3 else 'misses winning the exchange or two pawns'
        elif d >= 2: k = 'two or more points, partly each'
        elif d == 1: k = 'one pawn'
        else: k = 'no material'
    r['why'] = k; c[k] += 1; by[lab][k] += 1; ex[k].append(r)
print(n, 'slips'); 
for lab in ('blunder', 'mistake', 'inaccuracy'):
    t = sum(by[lab].values()); print(f'\n{lab}: {t}'); [print(f'   {100*v/t:5.1f}%  {k}') for k, v in by[lab].most_common()]
json.dump(R, open(sys.argv[1].replace('moves', 'why'), 'w'))
import random; random.seed(3)
for k in ('no material', 'one pawn'):
    print('\n' + k)
    for r in random.sample([r for r in ex[k] if r['loss'] >= 10], 9):
        g = G[r['g']]; b = chess.Board(r['fen']); bl = b.variation_san([chess.Move.from_uci(u) for u in g['a'][r['i']]['1']['pv'][:6]]); x = b.copy(); x.push(chess.Move.from_uci(g['u'][r['i']])); pl = x.variation_san([chess.Move.from_uci(u) for u in g['a'][r['i'] + 1]['1']['pv'][:6]])
        print(f"  {r['before']:.0f}->{r['after']:.0f} {r['san']} | best {bl} ({r['mb']}) | then {pl} ({r['mp']}) | {r['fen']}")
