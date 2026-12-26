# Reads the finished data reference and recomputes its examples and test values from what the text says, with code that shares nothing with the generator.
import re, json, sys, sqlite3, math, chess
from hashlib import sha256
doc = open(sys.argv[1]).read(); ok = lambda name, cond: print(('ok   ' if cond else 'WRONG'), name)
blocks = re.findall(r'```(\w*)\n(.*?)```', doc, re.S); sql = [b for l, b in blocks if l == 'sql'][0]; J = [json.loads(b) for l, b in blocks if l == 'json']; game, day, sett, gone = J
T = {}; sec = doc[doc.index('## 19. Examples and test values', doc.index('## 18. Limits and errors\n')):]
for l in sec.split('\n'):
    if l.startswith('| ') and l.count(' | ') == 2: a, b, c = l.strip('| \n').split(' | '); T.setdefault(a, []).append((b, c.strip().rstrip('|').strip()))
def esc(s):
    out = '"'
    for ch in s:
        o = ord(ch); out += {'"': '\\"', '\\': '\\\\', '\b': '\\b', '\t': '\\t', '\n': '\\n', '\f': '\\f', '\r': '\\r'}.get(ch) or ('\\u%04x' % o if o < 32 else ch)
    return out + '"'
def text(v):                                                                     # section 1, written by hand
    if v is None: return 'null'
    if v is True or v is False: return 'true' if v else 'false'
    if isinstance(v, int): return str(v)
    if isinstance(v, str): return esc(v)
    if isinstance(v, list): return '[' + ','.join(map(text, v)) + ']'
    return '{' + ','.join(esc(k) + ':' + text(v[k]) for k in sorted(v, key=lambda k: k.encode())) + '}'
h = lambda s: sha256(s.encode()).hexdigest(); fp = lambda v: h(text(v))[:16]; first = lambda n: T[n][0][1].split('`')[1]
sample = {'b': [1, None, '1/2-1/2'], 'a': 'é "x"\n'}; ok('JSON text', text(sample) == first('JSON text')); ok('fingerprint', fp(sample) == first('Fingerprint')); ok('review.moves', fp(game['log']) == first('`review.moves`') == game['review']['moves'])
ok('seen', fp({k: v for k, v in game.items() if k not in 'v id of kind left now played review del'.split()}) == first('`seen`') == gone['del']['seen'])
place = lambda m: h(' '.join(m))[:12]; ok('place', place(['e2e4', 'e7e5']) == first('Place'))
n = h(game['id'] + ' ' + 'e2e4 e7e5 d1h5')[:16]; ok("number for the reply", n == first("Number for the computer's reply") and f"{int(n, 16) / 2 ** 64:.6f}" in T["Number for the computer's reply"][0][1])
mine, theirs = game['log'].split(), 'e2e4 e7e5 d1h5 b8c6 h5f7 e8f7 <2 f1c4 g7g6'.split(); k = [x == y for x, y in zip(mine, theirs)].index(False) + 1; ok("second version", h(game['id'] + ' ' + ' '.join(mine[:k]))[:32] == first("Second version's ID"))
I = [c.strip('`') for _, c in T['ID of an import']]; ok('import IDs', I == [h('lichess.org/AbCd1234')[:32], h('chess.com/live/1234567890')[:32], h('\n'.join(['', 'e2e4 e7e5', 'Anna', 'Ben', '2026.11.01', '18:22:05', '*']))[:32]])
A, B, x, y = b'\x04' + b'\x11' * 64, b'\x04' + b'\x22' * 64, b'\x33' * 32, b'\x44' * 32; ok('pairing', sha256(b'chess-commit-1' + A + B + x).hexdigest() == first('Pairing, step 1') and '%06d' % (int.from_bytes(sha256(b'chess-code-1' + A + B + x + y).digest()[:8], 'big') % 10 ** 6) == T['Pairing, the code'][0][1])
line = []                                                                        # the current line, played by the rules of chess
for e in mine[:-1]: line = line[:-int(e[1:])] if e[0] == '<' else line + [e]
b = chess.Board(); F = [b.fen()]
for m in line: assert chess.Move.from_uci(m) in b.legal_moves; b.push_uci(m); F.append(b.fen())
ok('the example ends in checkmate', b.is_checkmate() and mine[-1] == '1-0:checkmate'); ok('left has one entry for each event', len(game['left']) == len(mine) and [i for i, v in enumerate(game['left']) if v is None] == [6, 10])
R = game['review']; ok('one entry for each position and move', len(R['scores']) == len(R['lines']) == len(F) and len(R['found']) == len(line) and R['scores'][-1] is None)
chance = lambda s: (100.0 if s == '#1' else None) if isinstance(s, str) else 50 + 50 * (2 / (1 + math.exp(-0.00368208 * max(-1000, min(1000, s)))) - 1)
W = [chance(s[0]) if s else 100.0 for s in R['scores']]; loss = []
for i, m in enumerate(line): d = (W[i] - W[i + 1]) * (1 if i % 2 == 0 else -1); loss.append(0 if R['lines'][i].split()[0] == m else max(0, d))
ok('losses 5.2 and 51.6, one key moment', round(loss[2], 1) == 5.2 and round(loss[5], 1) == 51.6 and [str(i + 1) for i, d in enumerate(loss) if d >= 10] == list(R['key']))
slip = {q for i, d in enumerate(loss) if d >= 5 for q in (i, i + 1)}; ok('lines have the promised length', all(l is None or len(l.split()) <= (12 if i in slip else 6) for i, l in enumerate(R['lines'])))
def legal(f, l):
    q = chess.Board(f)
    for m in l.split():
        if chess.Move.from_uci(m) not in q.legal_moves: return False
        q.push_uci(m)
    return True
ok('every stored line can be played', all(legal(F[i], l) for i, l in enumerate(R['lines']) if l) and all(legal(F[int(k) - 1], z['l']) for k, L in R['key'].items() for z in L))
S = [100 if d == 0 else min(100, max(0, 103.1668 * math.exp(-0.04354 * d) - 3.1669 + 1)) for d in loss]; V = [chance(15)] + W[1:]; w = min(8, max(2, len(line) // 10)); wt = []
for i in range(len(line)): lo = max(0, i + 1 - (w - 1)); z = V[lo:lo + w]; mu = sum(z) / w; wt.append(min(12, max(.5, math.sqrt(sum((q - mu) ** 2 for q in z) / w))))
acc = [(sum(a * q for a, q in zip(S[c::2], wt[c::2])) / sum(wt[c::2]) + len(S[c::2]) / sum(1 / max(1, a) for a in S[c::2])) / 2 for c in (0, 1)]; ok('accuracy', T['Accuracy'][0][1] == f'White {acc[0]:.1f}, Black {acc[1]:.1f}')
base = {600: 600, 800: 750, 1000: 925, 1200: 1150, 1400: 1250, 1600: 1400, 1800: 1550, 2000: 1750, 2200: 2050}; P = sorted(base.items()); lab = 1000
sett_ = next(a + (c - a) * (lab - b1) / (d - b1) for (a, b1), (c, d) in zip(P, P[1:]) if b1 <= lab <= d); ok('"about 1000" is setting 1067', round(sett_) == 1067 == game['black']['setting'] and R['level'] == [1230, 1067])
nt = game['notes']; q = ['e2e4', 'e7e5', 'd1h5', 'b8c6', 'f1c4']; ok('places of the added variation', set(nt) == {'you', 'l:' + place(q + ['g7g6']), 'l:' + place(q + ['g7g6', 'h5f3'])} and nt['l:' + place(q + ['g7g6'])][0]['from'] == place(q))
d = sqlite3.connect(':memory:'); d.executescript(sql); ok('the tables can be created', len([1 for r in d.execute("select 1 from sqlite_master where type='table' and name in ('record','state','library','own','entry','search')")]) == 6)
import datetime as D; ok('the day record holds that day', all(D.datetime.fromtimestamp(v[1][0] / 1000, D.timezone(D.timedelta(hours=2))).date().isoformat() == day['day'] for v in day['e'].values()) and day['device'] == 'k7q2m4xa')
print(T['Accuracy'], acc, [round(x, 3) for x in loss], [round(x, 2) for x in S], [round(x, 3) for x in wt], [round(x, 2) for x in V])
