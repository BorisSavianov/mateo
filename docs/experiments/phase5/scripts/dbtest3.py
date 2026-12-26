# The final layout: one table of records exactly as iCloud holds them, and small tables worked out from them for lists, ratings and search
import sqlite3, json, pickle, random, time, os, sys, chess
src, out, N = sys.argv[1], sys.argv[2], int(sys.argv[3]); random.seed(2); M = min(N, 2500)
G = [g for g in pickle.load(open(src, 'rb')) if g['k'] in 'RB' and 20 <= len(g['s']) <= 200]; random.shuffle(G); G = G[:M]; E = json.load(open(sys.argv[4]))
J = lambda x: json.dumps(x, separators=(',', ':')).encode()
def game(g, i):
    b = chess.Board(); log = []
    for s in g['s']: m = b.push_san(s); log.append(m.uci())
    e = E[i % len(E)]; n = len(log); S, B, V, F = [], [], [], []
    for k in range(n):
        j = k % len(e['u']); a = e['a'][j]; one = a['1']; p = e['p'][j]; S.append([one['v'] if one['k'] == 'cp' else '#%d' % one['v'], a['2']['v'] if a.get('2') and a['2']['k'] == 'cp' else None]); B.append(' '.join(one['pv'][:6])); F.append([round(1000 * p.get(e['u'][j], 0)), round(1000 * p.get(one['pv'][0], 0))])
    K = {str(k): [[e['a'][k % len(e['u'])]['1']['v'], ' '.join(e['a'][k % len(e['u'])]['1']['pv'][:12])]] * 3 for k in random.sample(range(n), min(10, n))}
    return dict(v=1, of=None, kind='computer', begun='2026-12-26T09:14:05+02:00', white=dict(you=True), black=dict(engine='maia3-23m-1', setting=1000, style='natural', opening='C50', pace='natural', label=1000), clock='600+0', log=' '.join(log) + ' 0-1:resignation', left=[(x or 0) * 1000 for x in g['c']], played=[1798266845123, 'k7q2'], notes={}, **{'del': dict(on=False, at=[0, ''], seen=None)}), dict(v=1, moves='9f2c1a77d0e4', engine='stockfish-19', net='1a298aa575a0', size=[300000, 3000000], maia='maia3-23m-1', level=[1000, 1000], scores=S, lines=B, found=F, key=K, done=n)
if os.path.exists(out): os.remove(out)
d = sqlite3.connect(out); d.executescript('''pragma page_size=4096; pragma journal_mode=wal; pragma synchronous=normal;
create table record(name text primary key, kind int not null, body blob not null, unsent int not null default 0, edit int not null default 0, tag blob, held blob);
create index record_unsent on record(kind) where unsent=1;
create table library(id text primary key, begun real, finished int, deleted real, result int, how int, white text, black text, label int, moves int, opening text, you int, of text, accuracyWhite real, accuracyBlack real, graph blob);
create index library_list on library(finished, begun desc) where deleted is null;
create table attempt(id text primary key, puzzle text, at real, rated int, rating int, deviation int, solved int, how int, day text); create index attempt_puzzle on attempt(puzzle); create index attempt_at on attempt(at);
create virtual table search using fts5(id unindexed, words);''')
t = time.time(); made = [game(g, i) for i, g in enumerate(G)]; gen = time.time() - t; t = time.time(); size = []; plain = []
for i in range(N):
    g = G[i % M]; a, r = made[i % M]; ID = f'{random.getrandbits(128):032x}'; full = J(dict(a, id=ID, review=r)); size.append(len(full)); plain.append(len(J(dict(a, id=ID))))
    d.execute('insert into record values(?,1,?,0,0,?,null)', ('game-' + ID, full, os.urandom(1717) if i % 200 == 0 else None)); d.execute('insert into library values(?,?,1,null,?,?,?,?,1000,?,?,?,null,78.2,81.0,?)', (ID, 1.7e9 + i * 9000, i % 3, i % 7, 'You', 'player%d' % (i % 900), len(g['s']), g['op'], i % 2, bytes(random.randrange(256) for _ in range(min(len(g['s']), 200))))); d.execute('insert into search values(?,?)', (ID, f"{g['op']} {g['eco']} player{i % 900}"))
P = N * 3; per = 12; days = []
for k in range(0, P, per):
    T = {}
    for i in range(k, min(P, k + per)):
        ID = f'{random.getrandbits(48):012x}'; pz = '%05x' % random.getrandbits(20); T[ID] = [dict(p=pz, rated=True, r=1100, rd=80, ok=True, ms=31000, how='session', day='2026-12-26'), [1798266845123, 'k7q2']]; d.execute('insert into attempt values(?,?,?,1,1100,80,1,1,?)', (ID, pz, 1.7e9 + i * 3000, '2026-12-26'))
    days.append(J(dict(v=1, e=T))); d.execute('insert into record values(?,2,?,0,0,null,null)', (f'day-k7q2-{k}', days[-1]))
d.commit(); d.execute('pragma wal_checkpoint(truncate)'); q = lambda s: (sorted(s)[len(s) // 2], sorted(s)[int(len(s) * .99)], max(s))
print(f'{N} games, {P} attempts, {time.time()-t:.1f} s to write; file {os.path.getsize(out)/1e6:.0f} MB'); print('game with its review: middle, 1 in 100, largest', q(size), '; without', q(plain), '; day of 12 attempts', q(days and [len(x) for x in days]))
for nm in ('record', 'library', 'attempt', 'search_data'): print('  ', nm, f"{d.execute('select sum(pgsize) from dbstat where name=?', (nm,)).fetchone()[0]/1e6:.1f} MB", end='')
print(); d.close(); d = sqlite3.connect(out); d.execute('pragma cache_size=-4000')
def tm(name, sql, *a, n=60, f=None):
    T = []
    for k in range(n): x = f(k) if f else a; t = time.perf_counter(); r = d.execute(sql, x).fetchall(); T.append(time.perf_counter() - t)
    T.sort(); print(f'  {name:46s} middle {1000*T[n//2]:.2f} ms, slowest {1000*T[-1]:.2f} ms, {len(r)} rows')
ids = [r[0] for r in d.execute('select id from library')]; random.shuffle(ids); C = 'select id, begun, result, how, white, black, label, moves, opening, you, accuracyWhite, accuracyBlack, graph from library where deleted is null and finished=1 '
tm('first 50 games', C + 'order by begun desc limit 50'); tm('50 games further down', C + 'and begun < ? order by begun desc limit 50', f=lambda k: (1.7e9 + random.random() * N * 9000,)); tm('search "ital"', "select id from search where words match 'ital*' limit 200"); tm('search "player77 sicil"', "select id from search where words match 'player77* sicil*' limit 200")
tm('open a game with its review', 'select body from record where name=?', f=lambda k: ('game-' + ids[k],)); tm('all attempts in order', 'select id, puzzle, rating, deviation, solved, at from attempt where rated=1 order by at', n=5); tm('what is unsent', 'select name from record where unsent=1')
x = J(dict(made[0][0], id=ids[0])); T = []
for k in range(200): t = time.perf_counter(); d.execute('begin immediate'); d.execute('update record set body=?, unsent=1, edit=edit+1 where name=?', (x, 'game-' + ids[0])); d.execute('update library set moves=moves+1 where id=?', (ids[0],)); d.commit(); T.append(time.perf_counter() - t)
T.sort(); print(f'  save one move                                  middle {1000*T[100]:.2f} ms, slowest {1000*T[-1]:.2f} ms'); t = time.time(); d.execute('vacuum into ?', (out + '.copy',)); print(f'  safety copy before an update: {time.time()-t:.2f} s'); os.remove(out + '.copy')
t = time.time(); n = 0
for (b,) in d.execute('select body from record where kind=1'): x = json.loads(b); n += len(x['log'])
print(f'  read every game again to rebuild the lists: {time.time()-t:.1f} s (Python)')
