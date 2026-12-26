# Do the label counts change if scores beyond ten pawns count as ten, as Lichess does? Also: how many puzzles would your own games give?
import json, sys, math, collections, chess
G = json.load(open(sys.argv[1])); N = 2 * len(G)
def run(cap):
    def wc(e): return (100.0 if e['v'] > 0 else 0.0) if e['k'] == 'mate' else 50 + 50 * (2 / (1 + math.exp(-0.00368208 * (max(-1000, min(1000, e['v'])) if cap else e['v']))) - 1)
    c = collections.Counter(); own = collections.Counter(); prev = {}
    for gi, g in enumerate(G):
        pl = None; pb = None
        for i in range(len(g['u'])):
            b = chess.Board(g['f'][i]); a, z = g['a'][i], g['a'][i + 1]; one = a['1']; two = a.get('2'); after = chess.Board(g['f'][i + 1]); before = wc(one); aft = (100.0 if after.is_checkmate() else 50.0) if z is None else 100 - wc(z['1']); best = one['pv'][0] == g['u'][i]; loss = 0 if best else max(0, before - aft); sec = wc(two) if two else None; n = b.legal_moves.count(); p = g['p'][i].get(g['u'][i], 0)
            m = chess.Move.from_uci(g['u'][i]); rec = b.is_capture(m) and i > 0 and chess.Move.from_uci(g['u'][i - 1]).to_square == m.to_square and chess.Board(g['f'][i - 1]).is_capture(chess.Move.from_uci(g['u'][i - 1]))
            if n > 1:
                miss = before >= 75 and loss >= 10 and aft >= 40 and (pl or 0) >= 10 and pb is not None and aft >= 100 - pb - 5
                if loss >= 5: c['blunder' if loss >= 20 else 'mistake' if loss >= 10 else 'inaccuracy'] += 1
                c['missed win'] += miss
                if best and sec is not None and before - sec >= 5: c['best'] += 1
                if best and sec is not None and before - sec >= 10 and before > 10 and sec < 90 and not rec and p < 1/3: c['strong'] += 1
                if loss >= 10 and sec is not None and before - sec >= 35:
                    own['a win you missed' if before >= 75 else 'a save you missed' if before >= 40 and aft < 40 else 'other'] += 1
            pl, pb = loss, before
    return {k: round(v / N, 2) for k, v in c.items()}, {k: round(v / N, 2) for k, v in own.items()}
print('as measured  ', *run(False)); print('capped at ten', *run(True))
