# Fills the final tables of the data reference with N games and 3N puzzle attempts, for speed tests only.
import sqlite3, json, pickle, random, time, os, sys, re
src, lines, ref, out, N = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], int(sys.argv[5]); random.seed(2); M = min(N, 2000)
sys.path.insert(0, sys.argv[6]); import chess
sql = [b for l, b in re.findall(r'```(\w*)\n(.*?)```', open(ref).read(), re.S) if l == 'sql'][0]
G = [g for g in pickle.load(open(src, 'rb')) if g['k'] in 'RB' and 20 <= len(g['s']) <= 200 and not any(x in ('eval', 'clk') or x.startswith('[') for x in g['s'])]; random.shuffle(G); G = G[:M]; E = json.load(open(lines)); J = lambda x: json.dumps(x, separators=(',', ':'), sort_keys=True).encode()
sc = lambda x: None if x is None else (x['v'] if x['k'] == 'cp' else '#%d' % x['v'])
def game(g, i):
    b = chess.Board(); log = []
    for s in g['s']: m = b.push_san(s); log.append(m.uci())
    e = E[i % len(E)]; n = len(log); S, L, F = [], [], []
    for k in range(n + 1):
        j = k % len(e['u']); a = e['a'][j]; S.append([sc(a['1']), sc(a.get('2'))]); L.append(' '.join(a['1']['pv'][:12 if k % 9 == 0 else 6]))
        if k < n: F.append([random.randrange(1000), random.randrange(1000)])
    K = {str(k + 1): [{'s': sc(e['a'][k % len(e['u'])]['1']), 'l': ' '.join(e['a'][k % len(e['u'])]['1']['pv'][:12])}] * 3 for k in sorted(random.sample(range(n), min(9, n)))}
    rv = dict(moves='9f2c44aa01b2c3d4', engine='stockfish-19', net='1a298aa575a0', size=[300000, 3000000], maia='maia3-23m-1', level=[1230, 1067], scores=S, lines=L, found=F, key=K, puzzles=[])
    return dict(v=1, of=None, kind='computer', begun='2026-12-26T09:14:05+02:00', white=dict(you=True), black=dict(engine='maia3-23m-1', setting=1067, style='natural', opening='C50', pace='natural', label=1000), clock='600+0', log=' '.join(log) + ' 0-1:resignation', left=[random.randrange(600000) for _ in range(n)], played=[1798266845123, 'k7q2'], notes={}, review=rv, **{'del': dict(on=False, at=[0, ''], seen=None)}), g
if os.path.exists(out): os.remove(out)
d = sqlite3.connect(out); d.execute('pragma page_size=4096'); d.execute('pragma journal_mode=wal'); d.execute('pragma synchronous=normal'); d.executescript(sql); t = time.time(); made = [game(g, i) for i, g in enumerate(G)]
cols = lambda tb: [r[1] for r in d.execute(f'pragma table_info({tb})')]; ins = lambda tb, r: d.execute(f"insert into {tb}({','.join(r)}) values({','.join('?' * len(r))})", list(r.values())); base = 1.7e9; size = []
for i in range(N):
    a, g = made[i % M]; ID = f'{random.getrandbits(128):032x}'; body = J(dict(a, id=ID)); size.append(len(body)); at = base + i * 4000
    ins('record', dict(name='game-' + ID, kind=1, body=body, unsent=0, edit=1)); ins('library', dict(id=ID, kind=1, begun=time.strftime('%Y-%m-%dT%H:%M:%S+02:00', time.gmtime(at)), played=at, ended=at + 900, finished=1, result=i % 3, how=i % 7, white='You', black='player%d' % (i % 900), you=0, setting=1067, style='natural', label=1000, counted=i % 2, moves=len(g['s']), opening=g['op'], accuracyWhite=78.2, accuracyBlack=81.0, graph=bytes(random.randrange(256) for _ in range(min(len(g['s']), 200))))); ins('search', dict(id=ID, words=f"You player{i % 900} {g['op']} C50 computer"))
P = N * 3; per = 12
for k in range(0, P, per):
    T = {}
    for i in range(k, min(P, k + per)):
        ID = f'{random.getrandbits(48):012x}'; pz = '%05x' % random.getrandbits(20); at = base + i * 1300; ok = random.random() < .7; rt = random.randrange(800, 1400)
        T[ID] = [dict(p=pz, r=rt, rd=80, ok=ok, ms=31000, how='session'), [int(at * 1000), 'k7q2']]; ins('entry', dict(id=ID, kind=1, at=at, device='k7q2', day=time.strftime('%Y-%m-%d', time.gmtime(at)), puzzle=pz, rating=rt, deviation=80, solved=int(ok), wrong=None, ms=31000, how=1))
    ins('record', dict(name=f'day-k7q2-{k}', kind=2, body=J(dict(v=1, e=T)), unsent=0, edit=1))
d.commit(); d.execute('pragma wal_checkpoint(truncate)'); d.execute('pragma journal_mode=delete'); d.close(); size.sort(); print(f'{N} games, {P} attempts, {os.path.getsize(out)/1e6:.0f} MB, a game with review: middle {size[N//2]} bytes, largest {size[-1]}, {time.time()-t:.0f} s')
