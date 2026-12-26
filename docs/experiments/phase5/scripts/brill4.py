# A sacrifice is a choice: some other move would have kept the material, this one lets two points or more be taken
import json, sys, chess
sys.path.insert(0, sys.argv[3]); from cands import see, VAL
from multiprocessing import Pool
def risk(b, m):
    got = 0 if not b.is_capture(m) else VAL[b.piece_type_at(m.to_square) or 1]; b.push(m)
    x = 0 if b.is_checkmate() else max([see(b, q) for q in {y.to_square for y in b.legal_moves if b.is_capture(y) and b.piece_type_at(y.to_square) not in (None, 1)}], default=0); b.pop(); return x - got
def f(r):
    b = chess.Board(r['f']); return min(risk(b, m) for m in list(b.legal_moves))
if __name__ == '__main__':
    S = json.load(open(sys.argv[1])); N = 2 * int(sys.argv[2]); g = lambda n: f'{n:4d} one in {N/max(1,n):.0f}'
    with Pool(7) as P: M = P.map(f, S, chunksize=10)
    for r, m in zip(S, M): r['keep'] = m; r['choice'] = r['risk'] - max(0, m)
    ok = [r for r in S if (r['best'] or r['loss'] < 2) and r['after'] >= 50 and not r['chk'] and r['choice'] >= 2]
    for sec in (95, 90, 80):
        A = [r for r in ok if r['second'] < sec]; print(f'offered by choice, second < {sec}:', g(len(A)), '|', '  '.join(f'found by <{int(100*l)}%: {g(sum(r["p"] < l for r in A))}' for l in (.5, .33, .25, .2, .1)))
    json.dump(S, open(sys.argv[1], 'w'))
    A = sorted([r for r in ok if r['second'] < 90 and r['p'] < .33], key=lambda r: (r['id'], r['i'])); print(len(A))
    for r in A[::3]: print(f"{r['id']} {r['i']//2+1}{'.' if r['i']%2==0 else '...'}{r['san']:7s} found {100*r['p']:.0f}%  {r['before']:.0f}->{r['after']:.0f} second {r['second']:.0f} offers {r['what']} took {r['took']} {r['linesan']}")
