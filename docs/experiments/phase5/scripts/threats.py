# How sound are the last two names? Count them with the strict condition: the first move really threatens something besides the piece that falls.
import sys, runpy, collections, json, chess
sys.argv = [sys.argv[0]] + sys.argv[1:4]; sys.path.insert(0, sys.argv[3]); import motifs as M
R, G = M.R, M.G; c = collections.defaultdict(collections.Counter); tot = collections.Counter(); ex = []
for r in R:
    if r['legal'] < 2 or r['loss'] < 5 or 'mate in' in r['why'] or r['why'] == 'other': continue
    lab = 'blunder' if r['loss'] >= 20 else 'mistake' if r['loss'] >= 10 else 'inaccuracy'; g = G[r['g']]; i = r['i']; b = chess.Board(r['fen']); me = b.turn; a, z = g['a'][i], g['a'][i + 1]
    y = b.copy(); y.push(chess.Move.from_uci(g['u'][i]))
    for fen, line, w in ((y.fen(), z['1']['pv'] if z else [], not me), (r['fen'], a['1']['pv'], me)):
        if not line: continue
        p = M.pattern(fen, line, w)
        if p and p[0] in ('two threats at once', 'check wins time'):
            q = chess.Board(fen); m = chess.Move.from_uci(line[0]); q.push(m); T = [chess.square_name(t) for t in M.targets(q, m.to_square, not w)]; X = p[1][1]; strict = any(t != X for t in T) or q.is_check(); c[p[0]]['strict' if strict else 'only one threat'] += 1
            if not strict: ex.append((g['id'], i, fen, line[:4], T, X))
print({k: dict(v) for k, v in c.items()}); [print(e) for e in ex[:6]]
