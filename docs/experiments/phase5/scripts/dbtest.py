# The planned tables with real games in them: size of records, size of the file, and how long the usual questions take
import sqlite3, json, pickle, random, time, os, sys, zlib, hashlib, chess
src, out, N = sys.argv[1], sys.argv[2], int(sys.argv[3]); random.seed(2)
G = [g for g in pickle.load(open(src, 'rb')) if g['k'] in 'RB' and 20 <= len(g['s']) <= 200]; random.shuffle(G); G = G[:N]
E = [g for g in json.load(open(sys.argv[4]))]                                    # 120 games with real engine output, used as patterns for reviews
def b36(n): return n and (b36(n // 36) + '0123456789abcdefghijklmnopqrstuvwxyz'[n % 36]) or ''
def game(g, i):
    b = chess.Board(); log = []
    for s in g['s']: m = b.push_san(s); log.append(m.uci())
    return dict(v=1, id=f'{random.getrandbits(128):032x}', source='computer' if i % 4 else 'import', white=dict(you=True) if i % 2 else dict(opponent=dict(engine='maia3-23m-1', setting=1000, style='natural', opening='C50', pace='natural', label=1000)), black=dict(you=True) if i % 2 == 0 else dict(opponent=dict(engine='maia3-23m-1', setting=1000, style='natural', opening=None, pace='natural', label=1000)), clock='600+0', started='2026-12-26T09:14:05+02:00', log=' '.join(log) + ' end:resign:w', left=[(x or 0) * 1000 for x in g['c']], played=['mjx3k2a1', 'k7q'], tags={}, notes={}, deleted=None)
def review(i, n, gid):                                                           # what a review keeps: one score, best move, the chance of the played and best move for every position; three lines at ten key moments
    e = E[i % len(E)]; P = []
    for k in range(n):
        j = k % len(e['u']); a = e['a'][j]; one = a['1']; p = e['p'][j]; P.append([one['v'] if one['k'] == 'cp' else 'm%d' % one['v'], one['pv'][0], a['2']['v'] if a.get('2') and a['2']['k'] == 'cp' else None, ' '.join(one['pv'][:6]), round(1000 * p.get(e['u'][j], 0)), round(1000 * p.get(one['pv'][0], 0))])
    K = {str(k): [[l.get('1')['v'], ' '.join(l['1']['pv'][:12])] for l in [e['a'][k % len(e['u'])]] * 3] for k in random.sample(range(n), min(10, n))}
    return dict(v=1, id=gid, engine='stockfish-19', net='1a298aa575a0', nodes=[300000, 3000000], maia='maia3-23m-1', level=[1000, 1000], positions=P, key=K, done=n)
if os.path.exists(out): os.remove(out)
d = sqlite3.connect(out); d.executescript('''pragma page_size=4096; pragma journal_mode=wal; pragma synchronous=normal;
create table game(id text primary key, body blob not null, started real, finished int, deleted int, source int, result int, how int, opponent text, moves int, opening text, colour int, label int) without rowid;
create index game_list on game(deleted, finished, started desc);
create table review(id text primary key, body blob not null, accuracyWhite real, accuracyBlack real, graph blob, complete int) without rowid;
create table fact(id text primary key, kind int, at real, body blob not null) without rowid; create index fact_kind on fact(kind, at);
create table setting(key text primary key, value blob, stamp text) without rowid;
create table sync(name text primary key, tag blob, unsent int not null) without rowid; create index sync_unsent on sync(unsent) where unsent=1;
create virtual table game_search using fts5(id unindexed, words);''')
t = time.time(); sg, sr, zg, zr = [], [], [], []
for i, g in enumerate(G):
    x = game(g, i); jb = json.dumps(x, separators=(',', ':')).encode(); r = review(i, len(g['s']), x['id']); jr = json.dumps(r, separators=(',', ':')).encode(); sg.append(len(jb)); sr.append(len(jr)); zg.append(len(zlib.compress(jb, 6))); zr.append(len(zlib.compress(jr, 6)))
    d.execute('insert into game values(?,?,?,?,?,?,?,?,?,?,?,?,?)', (x['id'], jb, 1.7e9 + i * 9000, 1, 0, i % 4, i % 3, i % 7, 'About 1000' if i % 4 else 'player%d' % (i % 900), len(g['s']), g['op'], i % 2, 1000)); d.execute('insert into review values(?,?,?,?,?,?)', (x['id'], jr, 78.2, 81.0, bytes(random.randrange(256) for _ in range(min(len(g['s']), 200))), 1)); d.execute('insert into game_search values(?,?)', (x['id'], f"{g['op']} {g['eco']} {'player%d' % (i % 900)}")); d.executemany('insert into sync values(?,?,0)', [('game-' + x['id'], os.urandom(1717)), ('review-' + x['id'], os.urandom(1717))])
for i in range(N * 3): b = json.dumps(dict(v=1, puzzle='%05x' % random.getrandbits(20), rating=1100, deviation=80, solved=True, ms=31000, kind='session', day='2026-12-26'), separators=(',', ':')).encode(); d.execute('insert into fact values(?,?,?,?)', (f'{random.getrandbits(128):032x}', 1, 1.7e9 + i * 3000, b)); d.execute('insert into sync values(?,?,0)', (f'fact-{i}-{random.getrandbits(64):x}', os.urandom(1717)))
d.commit(); d.execute('pragma wal_checkpoint(truncate)'); q = lambda s: (sorted(s)[len(s) // 2], sorted(s)[int(len(s) * .99)], max(s))
print(f'{N} games written in {time.time()-t:.1f} s; file {os.path.getsize(out)/1e6:.0f} MB'); print('game record: middle, 1 in 100, largest', q(sg), 'compressed', q(zg)); print('review record:', q(sr), 'compressed', q(zr))
for nm in ('game', 'review', 'fact', 'sync', 'game_search_data', 'game_list'):
    try: print('  ', nm, f"{d.execute('select sum(pgsize) from dbstat where name=?', (nm,)).fetchone()[0]/1e6:.1f} MB")
    except Exception as e: print('  ', nm, e); break
d.close(); d = sqlite3.connect(out); d.execute('pragma cache_size=-4000')
def tm(name, sql, *a, n=60, f=None):
    T = []
    for k in range(n): x = f(k) if f else a; t = time.perf_counter(); r = d.execute(sql, x).fetchall(); T.append(time.perf_counter() - t)
    T.sort(); print(f'  {name:52s} middle {1000*T[n//2]:.2f} ms, slowest {1000*T[-1]:.2f} ms, {len(r)} rows')
ids = [r[0] for r in d.execute('select id from game')]; random.shuffle(ids)
tm('first 50 games in the list', 'select g.id, started, result, how, opponent, moves, opening, colour, accuracyWhite, accuracyBlack, graph from game g left join review r on r.id=g.id where deleted=0 and finished=1 order by started desc limit 50')
tm('50 games deep in the list', 'select g.id, started, result, how, opponent, moves, opening, colour, accuracyWhite, accuracyBlack, graph from game g left join review r on r.id=g.id where deleted=0 and finished=1 and started < ? order by started desc limit 50', f=lambda k: (1.7e9 + random.random() * N * 9000,))
tm('search "ital"', "select id from game_search where words match 'ital*' limit 200"); tm('search "player77 sicil"', "select id from game_search where words match 'player77* sicil*' limit 200"); tm('open one game with its review', 'select g.body, r.body from game g join review r on r.id=g.id where g.id=?', f=lambda k: (ids[k],)); tm('all attempts, oldest first (to work out the rating)', 'select body from fact where kind=1 order by at', n=5); tm('what still has to be sent', 'select name from sync where unsent=1')
x = d.execute('select body from game where id=?', (ids[0],)).fetchone()[0]; T = []
for k in range(200): t = time.perf_counter(); d.execute('begin immediate'); d.execute('update game set body=?, moves=moves+1 where id=?', (x, ids[k])); d.execute('update sync set unsent=1 where name=?', ('game-' + ids[k],)); d.commit(); T.append(time.perf_counter() - t)
T.sort(); print(f'  save one move (whole game and its unsent mark)       middle {1000*T[100]:.2f} ms, slowest {1000*T[-1]:.2f} ms'); t = time.time(); d.execute('vacuum into ?', (out + '.copy',)); print(f'  safety copy before an update: {time.time()-t:.2f} s'); os.remove(out + '.copy')
