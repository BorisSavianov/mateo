import json, sys
S = json.load(open(sys.argv[1])); N = 2 * int(sys.argv[2]); g = lambda n: f'{n:4d}  one in {N/max(1,n):.0f} games'
base = [r for r in S if (r['best'] or r['loss'] < 2) and r['after'] >= 50 and not r['chk'] and r['bal'] and r['bal'][0] <= -2]
def stays(r): return len(r['bal']) < 2 or r['bal'][1] <= -2                      # still two points down after your own next move (or it is mate)
def held(r): return stays(r) and (len(r['bal']) < 4 or r['bal'][3] <= -2 or r['mate'])
for sec in (101, 95, 90):
    for nm, f in (('taken', lambda r: True), ('not won back at once', stays), ('not won back within two moves', held)):
        A = [r for r in base if r['second'] < sec and f(r)]; print(f'second < {sec:3d}, {nm:30s}', g(len(A)), '|', '  '.join(f'found by <{int(100*l)}%: {g(sum(r["p"] < l for r in A))}' for l in (.5, .33, .2, .1)))
print()
A = sorted([r for r in base if r['second'] < 90 and stays(r) and r['p'] < .33], key=lambda r: r['p'])
for r in A: print(f"{r['id']} {r['i']//2+1}{'.' if r['i']%2==0 else '...'}{r['san']:7s} found {100*r['p']:.0f}%  {r['before']:.0f}->{r['after']:.0f} second {r['second']:.0f}  {r['bal'][:5]} {r['linesan']}")
