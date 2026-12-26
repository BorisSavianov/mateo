# Which of the candidates are real sacrifices, how hard were they to find, and how often would each rule fire?
import json, sys, math, chess
C = json.load(open(sys.argv[1])); VAL = {1: 1, 2: 3, 3: 3, 4: 5, 5: 9, 6: 0}; N = 2 * int(sys.argv[2]); show = int(sys.argv[3])
def wc(e): return (100.0 if e['v'] > 0 else 0.0) if e['k'] == 'mate' else 50 + 50 * (2 / (1 + math.exp(-0.00368208 * e['v'])) - 1)
def mat(b, c): return sum(VAL[p.piece_type] * (1 if p.color == c else -1) for p in b.piece_map().values())
S = []
for r in C:
    b = chess.Board(r['f']); c = b.turn; a, z = r['a'], r['b']
    if '1' not in z: continue
    one, two = a['1'], a.get('2'); r['before'] = wc(one); r['after'] = 100 - wc(z['1']); r['second'] = wc(two) if two else 0; r['best'] = one['pv'][0] == r['u']; r['loss'] = 0 if r['best'] else r['before'] - r['after']
    x = b.copy(); m0 = mat(b, c); x.push(chess.Move.from_uci(r['u'])); bal = []
    for u in z['1']['pv'][:8]: x.push(chess.Move.from_uci(u)); bal.append(mat(x, c) - m0)
    r['bal'] = bal; r['mate'] = x.is_checkmate(); r['linesan'] = chess.Board(r['z']).variation_san([chess.Move.from_uci(u) for u in z['1']['pv'][:6]]); S.append(r)
def per(n, L): print(f'{n:86s} {len(L):4d}   one in {N/max(1,len(L)):.0f} games for each player'); return L
A = per('sound: engine choice or loses under 2 points', [r for r in S if r['best'] or r['loss'] < 2])
A = per('  not worse afterwards (50 or more)', [r for r in A if r['after'] >= 50])
A = per('  matters: the second-best move leaves less than 90', [r for r in A if r['second'] < 90])
A = per('  not in check before', [r for r in A if not r['chk']])
T1 = per('  a: the engine takes, you are 2+ points down straight away', [r for r in A if r['bal'] and r['bal'][0] <= -2])
T2 = per('  b: a, and still 2+ down after your next move', [r for r in T1 if len(r['bal']) < 2 or r['bal'][1] <= -2])
T3 = per('  c: b, and still 2+ down after the reply and your move after that', [r for r in T2 if len(r['bal']) < 4 or r['bal'][3] <= -2 or r['mate']])
O = per('  d: something was left to be taken, but the engine declines', [r for r in A if r['bal'] and r['bal'][0] > -2])
json.dump(S, open(sys.argv[4], 'w'))
for r in T2[:show]: print(f"  https://lichess.org/{r['id']} {r['i']//2+1}{'.' if r['i']%2==0 else '...'}{r['san']}", f"{r['before']:.0f}->{r['after']:.0f} second {r['second']:.0f}", 'bal', r['bal'][:6], r['linesan'])
print('declined:'); 
for r in O[:12]: print(f"  {r['id']} {r['i']//2+1}{'.' if r['i']%2==0 else '...'}{r['san']}", f"{r['before']:.0f}->{r['after']:.0f} second {r['second']:.0f}", 'risk', r['risk'], 'bal', r['bal'][:6], r['linesan'])
