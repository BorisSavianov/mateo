# Offered material, whether or not the engine takes it. Was the piece already lost before the move (then nothing was offered)?
import json, sys, chess
sys.path.insert(0, sys.argv[3]); from cands import see, VAL
S = json.load(open(sys.argv[1])); N = 2 * int(sys.argv[2]); g = lambda n: f'{n:4d} one in {N/max(1,n):.0f}'
for r in S:
    b = chess.Board(r['f']); m = chess.Move.from_uci(r['u']); got = 0 if not b.is_capture(m) else VAL[b.piece_type_at(m.to_square) or 1]
    n = b.copy(); n.push(chess.Move.null()) if not b.is_check() else None
    r['threat'] = max([see(n, q) for q in {x.to_square for x in n.legal_moves if n.is_capture(x) and n.piece_type_at(x.to_square) not in (None, 1)}], default=0) if not b.is_check() else 0
    r['new'] = r['risk'] - r['threat']; r['took'] = bool(r['bal']) and r['bal'][0] <= -2
    z = chess.Board(r['z']); c = [(see(z, q), chess.square_name(q)) for q in {x.to_square for x in z.legal_moves if z.is_capture(x) and z.piece_type_at(x.to_square) not in (None, 1)}]; r['what'] = max(c, default=(0, ''))
ok = [r for r in S if (r['best'] or r['loss'] < 2) and r['after'] >= 50 and not r['chk']]
for sec in (95, 90):
    for nm, f in (('offered', lambda r: True), ('offered by this move (not already lost)', lambda r: r['new'] >= 2), ('taken by the engine', lambda r: r['took']), ('taken, offered by this move', lambda r: r['took'] and r['new'] >= 2)):
        A = [r for r in ok if r['second'] < sec and f(r)]; print(f'second < {sec}  {nm:42s}', g(len(A)), '|', '  '.join(f'<{int(100*l)}%: {g(sum(r["p"] < l for r in A))}' for l in (.5, .33, .2, .1)))
json.dump(S, open(sys.argv[1], 'w'))
A = sorted([r for r in ok if r['second'] < 95 and not r['took'] and r['p'] < .33 and r['new'] >= 2], key=lambda r: r['p'])
print('\nengine declines, offered by this move:', len(A))
for r in A[::3]: print(f"{r['id']} {r['i']//2+1}{'.' if r['i']%2==0 else '...'}{r['san']:7s} found {100*r['p']:.0f}%  {r['before']:.0f}->{r['after']:.0f} second {r['second']:.0f} offers {r['what']} {r['linesan']}")
B = sorted([r for r in ok if r['second'] < 95 and r['took'] and r['p'] < .33 and r['new'] < 2], key=lambda r: r['p'])
print('\ntaken, but it was already lost before:', len(B))
for r in B[::4]: print(f"{r['id']} {r['i']//2+1}{'.' if r['i']%2==0 else '...'}{r['san']:7s} found {100*r['p']:.0f}%  {r['before']:.0f}->{r['after']:.0f} second {r['second']:.0f} offers {r['what']} threat before {r['threat']} {r['linesan']}")
