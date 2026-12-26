# Pretend devices and a pretend iCloud: random play, edits, deletions, time offline, lost answers, crashes, wrong clocks, an emptied iCloud, reinstalls, one device on an older version.
import sys, random, copy, collections
from multiprocessing import Pool
from rules import *
FAULTS = ['records really deleted', 'random copy number', 'last writer wins', 'takeback shortens the log', 'removed lines leave no trace', 'change during sending lost', 'position saved before data', 'deletion always wins', 'undone deletion keeps its time',
          'replaced without merging', 'only Apple remembers unsent', 'plain clock time', 'copy named after all its moves', 'old version drops unknown parts', 'old version reads too much', 'emptied before the deletion was sent', 'held copy kept too long', 'the latest review stays', 'day replaced as a whole', 'emptying is refused by iCloud', 'hints from the longer game only', 'other keys of a table record dropped', 'thirty days counted from the stamp']
DAY = 86400; MOV = 'abcdefgh'
class Cloud:                                                                     # what Apple documents: refuses a save that did not start from the current version; never checks a delete
    def __init__(s): s.r = {}; s.seq = 0; s.gen = 0; s.gone = {}
    def save(s, n, tag, body):
        cur = s.r.get(n)
        if cur and cur[0] != tag: return 'changed', cur
        s.seq += 1; s.r[n] = (s.seq, copy.deepcopy(body)); s.gone.pop(n, None); return 'ok', s.r[n]
    def delete(s, n): s.seq += 1; s.r.pop(n, None); s.gone[n] = s.seq
    def changes(s, since): return [(n, t, copy.deepcopy(b)) for n, (t, b) in sorted(s.r.items(), key=lambda x: x[1][0]) if t > since], [n for n, q in s.gone.items() if q > since], s.seq
class Device:
    def __init__(s, name, cloud, rnd, F, old, log=None): s.n, s.c, s.rnd, s.F, s.old, s.say = name, cloud, rnd, F, old, log or (lambda *a: None); s.skew = rnd.choice([0, 0, 0, rnd.randint(-90000, 90000), rnd.choice([0, 400 * DAY])]); s.t = 0; s.wipe()
    def wipe(s): s.rows = {}; s.held = {}; s.token = 0; s.gen = s.c.gen; s.last = 0; s.engine = set(); s.known = {}; s.say(s.n, 'starts empty')
    def stamp(s, now):
        if s.F == 'plain clock time': return [now + s.skew, s.n]
        s.last = max(now + s.skew, s.last + 1); return [s.last, s.n]
    def saw(s, x):                                                               # a stamp never falls behind one already seen
        if isinstance(x, list) and len(x) == 2 and isinstance(x[0], int) and isinstance(x[1], str): s.last = max(s.last, x[0])
        elif isinstance(x, dict): [s.saw(v) for v in x.values()]
        elif isinstance(x, list): [s.saw(v) for v in x]
    def since(s, r):                                                             # when this device first saw the game as deleted, by its own clock; never sent anywhere
        b = r['body']; on = b['kind'] == 'game' and 'gone' not in b and b['del']['on']
        if not on: r['since'] = None
        elif not r.get('since') or r['since'][1] != b['del']['at']: r['since'] = (s.t + s.skew, b['del']['at'])       # another deletion starts the count again
    def note(s, b):
        if b['kind'] == 'game' and 'gone' not in b: s.known.setdefault(b['of'] or b['id'], set()).add(seen(b))
    def put(s, b):
        s.note(b); n = b['kind'] + '-' + b['id']; r = s.rows.setdefault(n, dict(tag=None)); r['body'] = copy.deepcopy(b); r['dirty'] = True; s.since(r); s.engine.add(n); s.say(s.n, 'saves', n, b)
    def receive(s, n, tag, theirs):
        s.saw(theirs); r = s.rows.get(n)
        if s.old and theirs.get('needs', 1) > 1:
            if s.F != 'old version reads too much':
                if n not in s.held or s.held[n][0] < tag: s.held[n] = (tag, theirs)
                s.say(s.n, 'holds', n, tag); return
            theirs = dict(theirs, notes={k: v for k, v in theirs['notes'].items() if not k.startswith('N')})
        if s.F != 'held copy kept too long': s.held.pop(n, None)                 # a version we can read replaces the one we were holding
        if s.old and s.F == 'old version drops unknown parts': theirs.pop('extra', None)
        if s.F == 'day replaced as a whole' and theirs['kind'] == 'day' and r: r.update(body=theirs, tag=tag, dirty=False); return
        s.note(theirs)
        if r is None: r = s.rows[n] = dict(body=theirs, tag=tag, dirty=False); s.since(r); s.forget(r); s.say(s.n, 'gets', n, tag, 'new', theirs); return
        if not r['dirty'] and ('gone' in theirs or s.F == 'replaced without merging'): r.update(body=theirs, tag=tag); s.since(r); s.forget(r); s.say(s.n, 'gets', n, tag, 'clean', theirs); return
        g, k = merge(r['body'], theirs, 'old' if s.old and not s.F else s.F, s.rnd); same = dig(g) == dig(theirs); s.say(s.n, 'merges', n, tag, r['body'], '+', theirs, '=', g, 'copy', k)
        r.update(body=g, tag=tag, dirty=not same); s.since(r); s.note(g); s.forget(r)
        if k: s.place(k)
    def forget(s, r):                                                            # iCloud's part of a record is kept only while something is unsent or the record is likely to change again
        b = r['body']
        if not r['dirty'] and not (b['kind'] == 'settings' or (b['kind'] == 'game' and 'gone' not in b and not (b['log'] and b['log'][-1].startswith('end')))): r['tag'] = None
    def place(s, k):
        m = 'game-' + k['id']; o = s.rows.get(m)
        if o is None: s.put(k); return
        h, more = join(k, o['body'], s.F, s.rnd)
        if dig(h) != dig(o['body']): s.put(h)
        if more: s.place(more)
    def send(s, limit, crash, edit=None):
        names = [n for n, r in s.rows.items() if r['dirty'] and n not in s.held and (s.F != 'only Apple remembers unsent' or n in s.engine)]; s.rnd.shuffle(names)
        for n in names[:limit]:
            r = s.rows[n]; sent = copy.deepcopy(r['body'])
            if s.F == 'records really deleted' and sent['kind'] == 'game' and sent['del']['on']: s.c.delete(n); s.rows.pop(n); continue
            what, (tag, body) = s.c.save(n, r['tag'], sent); s.say(s.n, 'sends', n, 'from', r['tag'], what, tag)
            if crash and s.rnd.random() < .5: s.engine = set(); s.say(s.n, 'stops, the answer is lost'); return
            if edit and s.rnd.random() < .3: edit(s)
            r = s.rows.get(n)
            if what == 'changed': s.receive(n, tag, copy.deepcopy(body)); s.engine.add(n)
            else: r.update(tag=tag, dirty=dig(r['body']) != dig(sent) and s.F != 'change during sending lost')
            if not r['dirty']: s.engine.discard(n)
            s.forget(r)
    def fetch(s, crash, late=False):
        ch, gone, tok = s.c.changes(s.token)
        if late: s.send(6, False)
        if s.F == 'position saved before data': s.token = tok
        stop = s.rnd.randint(0, len(ch)) if crash else len(ch)
        for n, t, b in ch[:stop]: s.receive(n, t, b)
        if stop < len(ch) or (crash and s.rnd.random() < .5): return
        for n in gone:
            r = s.rows.get(n)
            if r and not r['dirty']: s.rows.pop(n)
            elif r: r['tag'] = None
        s.token = tok
    def check_generation(s):                                                     # iCloud was emptied and the person chose "Upload again"
        if s.gen != s.c.gen:
            s.gen = s.c.gen; s.token = 0; s.say(s.n, 'uploads everything again')
            for r in s.rows.values(): r.update(tag=None, dirty=True)
    def update(s):                                                               # the older version is updated: what was held can now be read
        if s.old:
            s.old = False; s.say(s.n, 'is updated'); h, s.held = s.held, {}
            for n, (t, b) in list(h.items()): s.receive(n, t, b)
    def clear(s, now):
        for n, r in list(s.rows.items()):
            g = r['body']
            if g['kind'] == 'game' and 'gone' not in g and g['del']['on'] and (r['since'][0] if s.F != 'thirty days counted from the stamp' else g['del']['at'][0]) + 30 * DAY < now + s.skew and n not in s.held and (not r['dirty'] or s.F == 'emptied before the deletion was sent'):
                s.put(dict(kind='game', id=g['id'], of=g['of'], v=g['v'], gone=True, **{'del': g['del']})); s.empties.append(((g['id'], tuple(g['del']['at'])), now, s.n))
def shown(g): return {k for k, v in g['notes'].items() if v[0]}
def history(args, say=None):
    seed, F, steps, nd = args; rnd = random.Random(seed); cloud = Cloud(); two = rnd.random() < .5; D = [Device('ABC'[i], cloud, rnd, F, i == 0 and two, say) for i in range(nd)]
    now = 10_000_000; empties, first, fixed = [], {}, {}
    for d in D: d.empties = empties
    plays, dels, made, backs, hints, tops = [], [], [], [], [], []; facts = set(); reviews = []; writes = []; count = wiped = fresh = 0
    def games(d, live=True): return [r['body'] for n, r in d.rows.items() if r['body']['kind'] == 'game' and 'gone' not in r['body'] and n not in d.held and r['body']['del']['on'] != live]
    def write(d, where, table, key, value):                                      # one entry of a table of entries; remember which earlier entry the person was looking at
        writes.append((where, key, table.get(key, [None, [0, '']])[1], value, d.stamp(now))); table[key] = [value, writes[-1][4]]
    def act(d):
        nonlocal count; x = rnd.random(); gs = games(d)
        if x < .12 or not gs:
            if rnd.random() < .15: i = 'file' + rnd.choice('12'); log = ['m' + i, 'end']
            else: count += 1; i = f'g{count}'; log = []
            o = d.rows.get('game-' + i)
            if 'game-' + i in d.held: return
            if o and 'gone' not in o['body'] and not o['body']['del']['on']: return
            g = copy.deepcopy(o['body']) if o and 'gone' not in o['body'] else dict(kind='game', id=i, of=None, v=1, log=log, aids=[], clock=[0, 0], played=d.stamp(now), notes={})
            g['del'] = dict(on=False, at=d.stamp(now) if i.startswith('file') else [0, ''], seen=None)
            if o or i.startswith('file'): backs.append((i, o['body']['del']['at'] if o else None, g['del']['at']))      # importing a file brings its game back, also where nobody knew that it had been deleted
            d.put(g); plays.append((i, list(g['log']))); made.append((i, d.n, seen(g))); return
        g = copy.deepcopy(rnd.choice(gs)); L = g['of'] or g['id']; over = bool(g['log']) and g['log'][-1].startswith('end')
        if x < .5 and not over:
            y = rnd.random()
            if y < .75: g['log'] = g['log'] + [rnd.choice(MOV)]
            elif y < .9 and len(g['log']) >= 2: g['log'] = g['log'] + ['<2'] if F != 'takeback shortens the log' else g['log'][:-2]
            else: g['log'] = g['log'] + [rnd.choice(['end resign w', 'end resign b', 'end agreed'])]
            g['clock'] = [rnd.randint(0, 9), rnd.randint(0, 9)]; g['played'] = d.stamp(now); plays.append((L, list(g['log'])))
            if rnd.random() < .15: g['aids'] = sorted({*g['aids'], len(g['log'])}); hints.append((L, list(g['log']), len(g['log'])))
        elif x < .62: write(d, g['id'], g['notes'], rnd.choice('12') + rnd.choice('xyz') * rnd.randint(1, 2), rnd.randint(1, 99))
        elif x < .67 and shown(g):
            for p in [rnd.choice(sorted(shown(g)))]: write(d, g['id'], g['notes'], p, 0)
        elif x < .70 and not d.old: write(d, g['id'], g.setdefault('extra', {}), 'e', rnd.randint(1, 99))
        elif x < .72 and not d.old: g['needs'] = 2; write(d, g['id'], g['notes'], 'N' + rnd.choice('xyz'), rnd.randint(1, 99))
        elif x < .77: g['del'] = dict(on=True, at=d.stamp(now), seen=seen(g)); first[g['id'], tuple(g['del']['at'])] = now; dels.append((L, list(g['log']), dict(g['notes']), g['del']['at'], g['id'], d.n, set(d.known.get(L, ())), {k: v[1] for k, v in {**g['notes'], **g.get('extra', {})}.items()}))
        elif x < .80:
            b = games(d, False)
            if b: g = copy.deepcopy(rnd.choice(b)); o = g['del']['at']; g['del'] = dict(on=False, at=d.stamp(now), seen=None); backs.append((g['id'], o, g['del']['at']))
            else: return
        elif x < .86:
            if not over: return
            new = dict(moves=dig(g['log']), engine=rnd.choice([1, 1, 1, 2]), size=rnd.choice([1, 3]), done=rnd.randint(1, 9)); reviews.append((g['id'], new)); g['review'] = max([r for r in (g.get('review'), new) if r and r['moves'] == new['moves']], key=rank); d.put(g); return
        elif x < .93:                                                            # one puzzle attempt, kept with the others of that device and day
            i = f'{rnd.getrandbits(40):x}'; facts.add(i); m = f'{d.n}-{now // DAY}'; r = d.rows.get('day-' + m); v = copy.deepcopy(r['body']) if r else dict(kind='day', id=m, v=1, e={}); v['e'][i] = [1, d.stamp(now)]; d.put(v); return
        else:
            r = d.rows.get('settings-one'); v = copy.deepcopy(r['body']) if r else dict(kind='settings', id='one', v=1, e={}); write(d, 'settings', v['e'], rnd.choice('pqr'), rnd.randint(1, 99))
            if not d.old and rnd.random() < .1: k = 'new' + rnd.choice('xy'); v[k] = 1; tops.append(k)                                       # a later version adds a key beside the table
            d.put(v); return
        d.put(g); made.append((L, d.n, seen(g)))
    for _ in range(steps):
        now += rnd.choice([5, 60, 3600, DAY, 20 * DAY]) if rnd.random() < .5 else 30; d = rnd.choice(D); x = rnd.random()
        for q in D: q.t = now
        if rnd.random() < .004: d.skew = 0; fixed[d.n] = 1                       # somebody puts the clock right
        if x < .62: act(d)
        elif x < .78: d.check_generation(); d.fetch(rnd.random() < .2, rnd.random() < .2)
        elif x < .93: d.check_generation(); d.send(rnd.randint(1, 6), rnd.random() < .15, act)
        elif x < .96: d.clear(now); d.engine = set()
        elif x < .97: d.update()
        elif x < .98 and not fresh and not wiped and not d.held and all(not r['dirty'] for r in d.rows.values()): fresh = 1; d.wipe()
        elif x > .995 and not wiped and not fresh: wiped = 1; cloud.r = {}; cloud.gone = {}; cloud.gen += 1
    for d in D: d.update()
    for rounds in range(60):                                                     # everyone comes online and nothing new happens
        for d in D: d.check_generation(); d.fetch(False); d.send(999, False)
        if all(not r['dirty'] for d in D for r in d.rows.values()) and all(d.token == cloud.seq for d in D): break
    bad = ['never finished'] if rounds == 59 else []; views = [{n: dig(r['body']) for n, r in d.rows.items()} for d in D]
    if any(v != views[0] for v in views): bad.append('devices differ')
    fin = {n: r['body'] for n, r in D[0].rows.items()}; G = collections.defaultdict(list)
    for g in fin.values():
        if g['kind'] == 'game': G[g['of'] or g['id']].append(g)
    for L, log in plays:                                                         # every sequence of moves ever reached is still there, unless someone who had seen it deleted it
        if not any('gone' not in g and prefix(log, g['log']) for g in G[L]) and not any(q[0] == L and prefix(log, q[1]) for q in dels): bad.append('moves lost'); break
    for L, gs in G.items():
        for g in gs:
            if 'gone' in g or not g['del']['on']: continue                       # nothing is deleted that no deleting device had seen
            q = [q for q in dels if q[0] == L]
            if not any(prefix(g['log'], z[1]) for z in q) or any(not any(z[2].get(p) == g['notes'][p] for z in q) for p in shown(g)): bad.append('unseen work deleted'); break
        live = [g['log'] for g in gs if 'gone' not in g and not g['del']['on']]
        if any(i != j and prefix(a, b) for i, a in enumerate(live) for j, b in enumerate(live)): bad.append('needless copy')
    final = {}
    for g in fin.values():
        if g['kind'] == 'game' and 'gone' not in g: final[g['id']] = {**g['notes'], **g.get('extra', {})}
        if g['kind'] == 'settings': final['settings'] = g['e']
    for where, key, over, value, st in writes:                                   # an entry someone knowingly replaced never returns, and the newest one is there
        have = final.get(where, {}).get(key)
        if any(q[4] == where and key in q[7] and tuple(q[7][key]) >= tuple(st) for q in dels): continue                         # it went with a version that was itself deleted
        if where not in final or (where != 'settings' and len(G.get(where, [])) != 1): continue       # with a second version, each keeps the entries made in it
        if have and have[1] == over and over != [0, '']: bad.append('older entry returned'); break
        if have is None or tuple(have[1]) < tuple(st): bad.append('entry lost'); break
    for L, log, notes, at, gid, who, knew, _ in dels:                               # a deletion holds unless someone else had worked on the game unseen, or it was brought back
        if any(q == L and w != who and c not in knew for q, w, c in made): continue
        for g in G[L]:
            if g['id'] == gid and 'gone' not in g and g['log'] == log and g['notes'] == notes and not g['del']['on'] and not any(b[0] == gid and tuple(b[2]) > tuple(at) for b in backs): bad.append('deletion forgotten'); break
    for gid, was, at in backs:                                                   # brought back on purpose: the same deletion does not take it away again
        if any(g['id'] == gid and g['del']['on'] and g['del']['at'] == was for g in fin.values() if g['kind'] == 'game') and not any(q[4] == gid and tuple(q[3]) > tuple(at) for q in dels): bad.append('deleted again'); break
    if {i for g in fin.values() if g['kind'] == 'day' for i in g['e']} != facts: bad.append('puzzle result lost')
    if any(k not in fin.get('settings-one', {}) for k in tops): bad.append('key of a later version lost')
    for L, log, n in hints:                                                      # a hint marks every version of the game that has the move it was asked at
        if len(G[L]) == 1 and any(prefix(log, g['log']) and n not in g['aids'] for g in G[L] if 'gone' not in g): bad.append('hint lost'); break       # after a split, each version keeps its own
    for i, r in reviews:                                                         # the best review ever made of exactly these moves is the one that is kept
        g = fin.get('game-' + i)
        if g and 'gone' not in g and dig(g['log']) == r['moves'] and not any(q[4] == i for q in dels) and (not g.get('review') or rank(g['review']) < rank(r)): bad.append('review lost'); break
    if any(g.get('review') and g['review']['moves'] != dig(g['log']) for g in fin.values() if g['kind'] == 'game' and 'gone' not in g): bad.append('review of other moves')
    if any(0 <= now0 - first[i] < 28 * DAY for i, now0, n in empties if i in first and n not in fixed): bad.append('emptied too early')
    now += 40 * DAY + 2 * 90000                                                  # six weeks later: deleted games are empty everywhere, also in iCloud, and nothing else has changed
    if F != 'records really deleted':
        keep = {n: dig(r['body']) for n, r in D[0].rows.items() if not (r['body']['kind'] == 'game' and r['body']['del']['on'])}
        for _ in range(8):
            for d in D: d.clear(now); d.fetch(False); d.send(999, False)
        for d in D:
            if any(r['body']['kind'] == 'game' and r['body']['del']['on'] and 'gone' not in r['body'] for r in d.rows.values()): bad.append('deleted game never emptied')
            if {n: dig(r['body']) for n, r in d.rows.items() if n in keep} != keep: bad.append('emptying changed something else')
        if any(b['kind'] == 'game' and b['del']['on'] and 'gone' not in b for _, b in cloud.r.values()): bad.append('deleted game still in iCloud')
        if any({n: dig(r['body']) for n, r in d.rows.items()} != {n: dig(b) for n, (_, b) in cloud.r.items()} for d in D): bad.append('devices differ after emptying')
    return seed, sorted(set(bad)), rounds, sum(len(g) - 1 for g in G.values() if g), len(plays) + len(writes), len(dels)
if __name__ == '__main__':
    n, steps, W = int(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3]); first = int(sys.argv[4]); which = sys.argv[5:] or ['none'] + FAULTS
    with Pool(W) as P:
        for F in which:
            F = None if F == 'none' else F
            for nd in (2, 3):
                R = P.map(history, [(s, F, steps, nd) for s in range(first, first + n)], chunksize=50); B = [r for r in R if r[1]]; c = collections.Counter(x for r in B for x in r[1])
                print(f"{F or 'the rules as designed':40s} {nd} devices  {n} histories  {sum(r[4] for r in R)} changes  {sum(r[5] for r in R)} deletions  {sum(r[3] for r in R)} second versions  WRONG: {len(B)} {dict(c)}" + (f"  seeds {[r[0] for r in B][:4]}" if B else ''), flush=True)
