import json, sys, collections
S = json.load(open(sys.argv[1])); N = 2 * int(sys.argv[2]); g = lambda n: f'{n:4d} one in {N/max(1,n):.0f}'
ok = [r for r in S if (r['best'] or r['loss'] < 2) and r['after'] >= 50 and not r['chk'] and r['choice'] >= 2 and r['second'] < 90 and r['i'] >= 0]
for gap in (0, 3, 5, 10):
    A = [r for r in ok if r['after'] - r['second'] >= gap or gap == 0]; print(f'second at least {gap} worse:', g(len(A)), '|', '  '.join(f'<{int(100*l)}%: {g(sum(r["p"] < l for r in A))}' for l in (.5, .33, .2, .1)))
c = collections.Counter((r['id'], r['i'] % 2) for r in ok if r['p'] < .33); print('player-games with one or more (<33%):', len(c), 'with two or more', sum(v > 1 for v in c.values()))
A = sorted([r for r in ok if r['after'] - r['second'] >= 5 and r['p'] < .33], key=lambda r: (r['id'], r['i']))
for r in A[1::3]: print(f"{r['id']} {r['i']//2+1}{'.' if r['i']%2==0 else '...'}{r['san']:7s} found {100*r['p']:.0f}%  {r['before']:.0f}->{r['after']:.0f} second {r['second']:.0f} offers {r['what']} took {r['took']} {r['linesan']}")
