# One complete record of each kind, with a real review, and the test values for the data reference.
import sys, json, hashlib, subprocess, chess
sys.path.insert(0, sys.argv[1]); import torch, maia; torch.set_grad_enabled(False)
exe, net, weights, out = sys.argv[2:6]
text = lambda x: json.dumps(x, sort_keys=True, separators=(',', ':'), ensure_ascii=False)
H = lambda s: hashlib.sha256(s.encode()).hexdigest(); dig = lambda x: H(text(x))[:16]
log = 'e2e4 e7e5 d1h5 b8c6 h5f7 e8f7 <2 f1c4 g8f6 h5f7 1-0:checkmate'
def line(log):
    L = []
    for e in log.split():
        if e[0] == '<': del L[-int(e[1:]):]
        elif ':' not in e: L.append(e)
    return L
U = line(log); b = chess.Board(); F = [b.fen()]
for u in U: b.push(chess.Move.from_uci(u)); F.append(b.fen())
assert b.is_checkmate()
def go(fen, nodes, k):
    p = subprocess.Popen([exe], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True); r = {}
    p.stdin.write(f'setoption name EvalFile value {net}\nsetoption name Hash value 32\nsetoption name MultiPV value {k}\nposition fen {fen}\ngo nodes {nodes}\n'); p.stdin.flush(); w = chess.Board(fen).turn
    for l in p.stdout:
        t = l.split()
        if l.startswith('bestmove'): break
        if ' pv ' in l and 'score' in t and 'bound' not in l: i = t.index('score'); v = int(t[i + 2]) * (1 if w else -1); r[int(t[t.index('multipv') + 1])] = ((f'#{v}' if t[i + 1] == 'mate' else v), t[t.index('pv') + 1:])
    p.stdin.write('quit\n'); p.stdin.flush(); p.wait(); return [r[x] for x in sorted(r)]
A = [go(f, 300000, 2) if not chess.Board(f).is_game_over() else None for f in F]
import math
def wc(s, white):                                                                # winning chance of one side
    v = (100.0 if s[1] != '-' else 0.0) if isinstance(s, str) else 50 + 50 * (2 / (1 + math.exp(-0.00368208 * max(-1000, min(1000, s)))) - 1); return v if white else 100 - v
slip = [False] * len(F); loss = []
for i, u in enumerate(U):
    w = i % 2 == 0; before = wc(A[i][0][0], w); after = wc(A[i + 1][0][0], w) if A[i + 1] else 100.0; d = 0 if A[i][0][1][0] == u else max(0, before - after); loss.append(round(d, 1))
    if d >= 5: slip[i] = slip[i + 1] = True
raw = [0 if A[i][0][1][0] == u else max(0, wc(A[i][0][0], i % 2 == 0) - (wc(A[i + 1][0][0], i % 2 == 0) if A[i + 1] else 100.0)) for i, u in enumerate(U)]
m = maia.Maia(weights).eval(); level = [1230, 1067]; found = []; b = chess.Board()
h = [maia.planes(b)]
for i, u in enumerate(U):
    me, op = (level[0], level[1]) if b.turn else (level[1], level[0]); x = torch.cat([h[0]] * (8 - len(h)) + h, 1); p, _, _ = m(x[None], torch.tensor([me]).float(), torch.tensor([op]).float()); M = [(y.uci(), maia.index(b, y)) for y in b.legal_moves]; q = torch.softmax(p[0].float()[[k for _, k in M]], 0).tolist(); P = {u2: y for (u2, _), y in zip(M, q)}
    found.append([round(1000 * P[u]), round(1000 * P.get(A[i][0][1][0], 0))]); b.push_uci(u); h = (h + [maia.planes(b)])[-8:]
keys = [i + 1 for i in range(len(U)) if loss[i] >= 10]; print('loss', loss, 'key moments', keys)
place = lambda moves: H(' '.join(moves))[:12] if moves else '0'
base = U[:5]                                                                     # the position after 3.Bc4
dev = 'k7q2m4xa'; t = 1799170930000; notes = {'you': ['w', [0, '']]}
notes['l:' + place(base + ['g7g6'])] = [{'m': 'g7g6', 'from': place(base), 'n': 1}, [t + 400000, dev]]; notes['l:' + place(base + ['g7g6', 'h5f3'])] = [{'m': 'h5f3', 'from': place(base + ['g7g6']), 'n': 1}, [t + 402000, dev]]
game = {'v': 1, 'id': H('example')[:32], 'of': None, 'kind': 'computer', 'begun': '2027-01-05T19:42:10+02:00', 'start': None, 'white': {},
        'black': {'engine': 'maia3-23m-1', 'setting': 1067, 'label': 1000, 'style': 'natural', 'opening': None, 'pace': 'natural'}, 'clock': '600+0', 'log': log,
        'left': [600000, 598700, 595200, 594100, 589400, 591800, None, 587000, 588300, 584500, None], 'now': [584500, 588300], 'aids': [], 'played': [t + 96000, dev], 'notes': notes,
        'review': {'moves': dig(log), 'engine': 'stockfish-19', 'net': '1a298aa575a0', 'size': [300000, 3000000], 'maia': 'maia3-23m-1', 'level': level,
                   'scores': [None if a is None else [a[0][0], a[1][0] if len(a) > 1 else None] for a in A], 'lines': [None if a is None else ' '.join(a[0][1][:12 if s else 6]) for a, s in zip(A, slip)], 'found': found,
                   'key': {str(k): [{'s': s, 'l': ' '.join(l[:12])} for s, l in go(F[k - 1], 3000000, 3)] for k in keys}, 'puzzles': []},
        'del': {'on': False, 'at': [0, ''], 'seen': None}}
day = {'v': 1, 'device': dev, 'day': '2027-01-05', 'e': {H('a')[:12]: [{'t': 'start', 'r': 1000}, [t - 9000000, dev]], H('b')[:12]: [{'t': 'try', 'p': '0aBcD', 'r': 1104, 'rd': 77, 'ok': False, 'wrong': 'g5f7', 'ms': 31000, 'how': 'session'}, [t - 8900000, dev]], H('c')[:12]: [{'t': 'rating', 'site': 'chess.com', 'pool': 'rapid', 'r': 1050}, [t - 8000000, dev]]}}
sett = {'v': 1, 'e': {'resigns': [True, [t - 5000000, dev]], 'new': [{'strength': 1000, 'style': 'natural', 'side': None, 'clock': '600+0', 'opening': None}, [t, dev]], 'name:chess.com:Example_1050': [True, [t - 7000000, dev]]}}
seen = {k: v for k, v in game.items() if k not in ('v', 'id', 'of', 'kind', 'left', 'now', 'played', 'review', 'del')}
gone = {'v': 1, 'id': game['id'], 'of': None, 'gone': True, 'del': {'on': True, 'at': [t + 900000, dev], 'seen': dig(seen)}}
mine, theirs = log.split(), log.split()[:8] + ['g7g6']; first = next(i for i, (x, y) in enumerate(zip(mine, theirs)) if x != y) + 1        # another device played on differently
V = {'fingerprint': (r'{"b": [1, null, "1/2-1/2"], "a": "é \"x\"\n"}', text({'b': [1, None, '1/2-1/2'], 'a': 'é "x"\n'}), dig({'b': [1, None, '1/2-1/2'], 'a': 'é "x"\n'})),
     'moves': dig(log), 'seen': dig(seen), 'place of 1.e4 e5': place(['e2e4', 'e7e5']), 'random number': (H(game['id'] + ' ' + ' '.join(log.split()[:4]))[:16], round(int(H(game['id'] + ' ' + ' '.join(log.split()[:4]))[:16], 16) / 2 ** 64, 6)),
     'second version': H(game['id'] + ' ' + ' '.join(mine[:first]))[:32], 'web lichess': H('lichess.org/AbCd1234')[:32], 'web chess.com': H('chess.com/live/1234567890')[:32],
     'file without address': H('\n'.join(['', 'e2e4 e7e5', 'Anna', 'Ben', '2026.11.01', '18:22:05', '*']))[:32]}
a65, b65 = b'\x04' + b'\x11' * 64, b'\x04' + b'\x22' * 64; x, y = b'\x33' * 32, b'\x44' * 32
V['commit'] = hashlib.sha256(b'chess-commit-1' + a65 + b65 + x).hexdigest(); V['code'] = '%06d' % (int.from_bytes(hashlib.sha256(b'chess-code-1' + a65 + b65 + x + y).digest()[:8], 'big') % 1000000)
import statistics
W = [wc(15, True)] + [wc(a[0][0], True) if a else 100.0 for a in A[1:]]; w = min(8, max(2, len(U) // 10)); acc = [100.0 if d == 0 else min(100, max(0, 103.1668 * math.exp(-0.04354 * d) - 3.1669 + 1)) for d in raw]
wt = [min(12, max(.5, statistics.pstdev(W[max(0, i + 2 - w):max(0, i + 2 - w) + w]))) for i in range(len(U))]
V['accuracy'] = [round((sum(a * x for a, x in zip(acc[c::2], wt[c::2])) / sum(wt[c::2]) + len(acc[c::2]) / sum(1 / max(1, a) for a in acc[c::2])) / 2, 1) for c in (0, 1)]; V['chances'] = [round(x, 1) for x in W]; V['weights'] = [round(x, 2) for x in wt]; V['scores of moves'] = [round(a, 1) for a in acc]
json.dump({'game': game, 'day': day, 'settings': sett, 'gone': gone, 'values': V, 'loss': loss, 'fens': F}, open(out, 'w'), ensure_ascii=False, indent=1)
print(json.dumps(game, ensure_ascii=False)); print(json.dumps(V, ensure_ascii=False, indent=1)); print(len(text(game)), 'bytes')
