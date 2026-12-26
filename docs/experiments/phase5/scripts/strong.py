# Strong: the only good move, and hard to find. Counted on the 120 games where every position has two lines.
import json, sys
R = json.load(open(sys.argv[1])); N = 240; ok = [r for r in R if r['legal'] > 1 and r['isbest'] and r['second'] is not None and not r['recap']]; g = lambda n: f'{n:4d} one in {N/max(1,n):.1f}'
for gap in (5, 10, 15, 20):
    A = [r for r in ok if r['before'] - r['second'] >= gap and r['before'] > 10 and r['second'] < 90]; print(f'second at least {gap} worse:', g(len(A)), '|', '  '.join(f'<{int(100*l)}%: {g(sum(r["p"] < l for r in A))}' for l in (.5, .33, .2, .1)))
B = [r for r in R if r['legal'] > 1 and r['isbest']]; print('best (engine choice):', g(len(B)), f"= {100*len(B)/sum(r['legal']>1 for r in R):.0f}% of moves"); u = [r for r in B if r['p'] < .5]; print('best and found by fewer than half:', g(len(u)))
o = [r for r in B if r['second'] is not None and r['before'] - r['second'] >= 5]; print('best and second at least 5 worse:', g(len(o)))
A = [r for r in ok if r['before'] - r['second'] >= 10 and r['before'] > 10 and r['second'] < 90 and r['p'] < .33]
for r in A[::5]: print(f"g{r['g']} {r['i']//2+1}{'.' if r['i']%2==0 else '...'}{r['san']:7s} found {100*r['p']:.0f}% {r['before']:.0f} second {r['second']:.0f} cap {r['cap']}", ' '.join(r['line'][:4]))
