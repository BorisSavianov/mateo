# Pretend devices and a pretend iCloud. Random play, edits, deletions, time offline, lost answers, crashes, wrong clocks, a wiped iCloud and reinstalls.
# After every history all devices must hold the same data, with nothing a person did missing. Faulty rules can be switched on to prove the checks notice them.
import sys, random, hashlib, json, copy, collections
from multiprocessing import Pool
FAULTS = ['real deletes', 'random copy id', 'last writer wins', 'takeback shortens', 'no shared version for lines', 'change during sending lost', 'position saved before data', 'later deletion wins', 'old answer accepted', 'only the engine remembers unsent', 'lost answers ignored']
def dig(x): return hashlib.sha256(json.dumps(x, sort_keys=True).encode()).hexdigest()[:16]
def prefix(a, b): return len(a) <= len(b) and b[:len(a)] == a
def content(g): return dig([g['log'], sorted(g['lines'])])
def close(lines): return sorted({l[:k] for l in lines for k in range(2, len(l) + 1)})       # a line is a string: first letter = where it starts, then moves
def flag(a, b): return max((a, b), key=lambda f: tuple(f['at']))
def purged(g): return g.get('purged', False)
def merge_game(base, mine, theirs, F, rnd):
    """What one device does when both changed a game. Returns the game under its old number and, if needed, a copy."""
    d = flag(mine['del'], theirs['del'])
    if purged(mine) or purged(theirs):
        if purged(mine) and purged(theirs): return dict(mine if tuple(mine['del']['at']) >= tuple(theirs['del']['at']) else theirs), []
        live, dead = (theirs, mine) if purged(mine) else (mine, theirs)
        g = copy.deepcopy(live)
        if live['del']['on'] and live['del']['seen'] == content(live): g['del'] = dict(on=True, at=d['at'], seen=content(live)); return g, []      # both deleted it: keep the contents until their own thirty days are up
        restored = not live['del']['on'] and tuple(live['del']['at']) > tuple(dead['del']['at'])
        if not restored and (content(live) == dead['del']['seen'] or (live is theirs and base is not None and not purged(base) and content(live) == content(base))): return dict(dead), []
        g['del'] = dict(on=False, at=d['at'], seen=None); return g, []
    if F == 'last writer wins':
        w = max((mine, theirs), key=lambda g: tuple(g['stamp'])); return copy.deepcopy(w), []
    copies = []
    if F == 'takeback shortens' and base is not None:                        # no shared version used for moves: longer list wins
        pass
    if prefix(mine['log'], theirs['log']) and mine['log'] != theirs['log']: play = theirs
    elif prefix(theirs['log'], mine['log']) and mine['log'] != theirs['log']: play = mine
    elif mine['log'] == theirs['log']: play = max((mine, theirs), key=lambda g: (tuple(g['stamp']), dig(g['clock'])))
    else:                                                                     # they went different ways: keep both
        g = copy.deepcopy(theirs); k = copy.deepcopy(mine); k['id'] = (hashlib.sha256((mine['id'] + '|'.join(mine['log'])).encode()).hexdigest()[:12] if F != 'random copy id' else '%012x' % rnd.getrandbits(48)); k['of'] = mine['of'] or mine['id']
        for x in (g, k): x['del'] = settle(x['del'], x, F)
        return g, [k]
    g = copy.deepcopy(play); m, t = set(mine['lines']), set(theirs['lines'])
    if base is None or purged(base) or F == 'no shared version for lines': L = m | t
    else: b = set(base['lines']); L = (m & t) | (m - b) | (t - b)
    g['lines'] = close(L); g['del'] = settle(d, g, F, mine, theirs); return g, copies
def settle(d, g, F, mine=None, theirs=None):
    if not d['on'] or F == 'later deletion wins': return d
    if mine and mine['del']['on'] and theirs['del']['on']: return dict(d, seen=content(g))      # both deleted it, so everything in it was seen by someone who deleted it
    return d if d['seen'] == content(g) else dict(on=False, at=d['at'], seen=None)             # the deleting device had not seen all of this
def merge_settings(a, b): return dict(kind='settings', id='settings', v={k: max((x['v'][k] for x in (a, b) if k in x['v']), key=lambda y: (tuple(y[1]), str(y[0]))) for k in set(a['v']) | set(b['v'])})
def merge_review(a, b): return copy.deepcopy(max((a, b), key=lambda r: (r['engine'], r['size'], r['done'], dig(r))))
def merge(base, mine, theirs, F, rnd):
    k = mine['kind']
    if k == 'game': return merge_game(base, mine, theirs, F, rnd)
    if k == 'settings': return merge_settings(mine, theirs), []
    if k == 'review': return merge_review(mine, theirs), []
    return copy.deepcopy(theirs), []
class Cloud:
    def __init__(s): s.r = {}; s.seq = 0; s.gen = 0; s.gone = {}
    def save(s, name, tag, body):
        cur = s.r.get(name)
        if cur and cur[0] != tag: return 'changed', cur
        if not cur and tag is not None and name in s.gone: tag = None        # deleted meanwhile: treated as new
        s.seq += 1; s.r[name] = (s.seq, copy.deepcopy(body)); s.gone.pop(name, None); return 'ok', s.r[name]
    def delete(s, name):                                                     # as the real one: no check whether someone changed it
        s.seq += 1; s.r.pop(name, None); s.gone[name] = s.seq
    def changes(s, since): return [(n, t, copy.deepcopy(b)) for n, (t, b) in sorted(s.r.items(), key=lambda x: x[1][0]) if t > since], [n for n, q in s.gone.items() if q > since], s.seq
class Device:
    def __init__(s, name, cloud, rnd, F):
        s.n, s.c, s.rnd, s.F = name, cloud, rnd, F; s.skew = rnd.choice([0, 0, 0, rnd.randint(-90000, 90000)]); s.wipe()
    def wipe(s): s.rows = {}; s.token = 0; s.gen = s.c.gen; s.last = 0; s.engine = set(); s.held = {}
    def stamp(s, now): s.last = max(now + s.skew, s.last + 1); return [s.last, s.n]
    def saw(s, body):                                                        # a stamp never falls behind one it has seen
        def walk(x):
            if isinstance(x, list) and len(x) == 2 and isinstance(x[0], int) and isinstance(x[1], str): s.last = max(s.last, x[0])
            elif isinstance(x, dict): [walk(v) for v in x.values()]
            elif isinstance(x, (list, tuple)): [walk(v) for v in x]
        walk(body)
    def note(s, body):
        if body['kind'] == 'game' and not purged(body): s.held.setdefault(body['of'] or body['id'], set()).add(content(body))
    def put(s, body):                                                        # one local change, saved whole
        s.note(body)
        n = body['kind'] + '-' + body['id']; r = s.rows.get(n)
        if r is None: s.rows[n] = dict(body=copy.deepcopy(body), base=None, tag=None, dirty=True, tried=[])
        else:
            if not r['dirty']: r['base'] = r['body']; r['dirty'] = True
            r['body'] = copy.deepcopy(body)
        s.engine.add(n)
    def receive(s, n, tag, theirs):
        s.saw(theirs); s.note(theirs); r = s.rows.get(n)
        if r is None: s.rows[n] = dict(body=theirs, base=None, tag=tag, dirty=False, tried=[]); return
        if r['tag'] is not None and tag <= r['tag'] and s.F != 'old answer accepted': return                 # older than what we already have
        if not r['dirty']: r.update(body=theirs, tag=tag, base=None, tried=[]); return
        if dig(theirs) in r['tried'] and s.F != 'lost answers ignored':           # our own earlier change coming back: the answer to it was lost
            same = dig(theirs) == dig(r['body']); r.update(tag=tag, base=None if same else theirs, dirty=not same, tried=[]); return
        g, copies = merge(r['base'], r['body'], theirs, s.F, s.rnd); same = dig(g) == dig(theirs)
        r.update(body=g, tag=tag, dirty=not same, base=None if same else theirs, tried=[])
        for k in copies:
            m = 'game-' + k['id']; o = s.rows.get(m)
            if o is None: s.rows[m] = dict(body=k, base=None, tag=None, dirty=True, tried=[]); s.engine.add(m)
            else:
                h, more = merge_game(o['base'] if o['dirty'] else o['body'], k, o['body'], s.F, s.rnd)
                if dig(h) != dig(o['body']): s.put(h)
    def send(s, limit, crash, edit=None):
        names = [n for n, r in s.rows.items() if r['dirty']] if s.F != 'only the engine remembers unsent' else [n for n in s.engine if n in s.rows and s.rows[n]['dirty']]; s.rnd.shuffle(names)
        for n in names[:limit]:
            r = s.rows[n]; sent = copy.deepcopy(r['body'])
            if s.F == 'real deletes' and sent['kind'] == 'game' and sent['del']['on'] and not purged(sent):
                s.c.delete(n); s.rows.pop(n); continue
            r['tried'] = (r['tried'] + [dig(sent)])[-8:]; what, (tag, body) = s.c.save(n, r['tag'], sent)
            if crash and s.rnd.random() < .5: s.engine = set(); return                     # the answer never arrives
            if edit and s.rnd.random() < .3: edit(s)                                       # the person carries on meanwhile
            r = s.rows.get(n)
            if r is None: continue
            if what == 'changed': s.receive(n, tag, copy.deepcopy(body)); s.engine.add(n)
            else:
                still = dig(r['body']) != dig(sent) and s.F != 'change during sending lost'; r.update(tag=tag, dirty=still, base=sent if still else None, tried=[])
                if not still: s.engine.discard(n)
    def fetch(s, crash):
        ch, gone, tok = s.c.changes(s.token)
        if s.F == 'position saved before data': s.token = tok
        stop = s.rnd.randint(0, len(ch)) if crash else len(ch)
        for n, t, b in ch[:stop]: s.receive(n, t, b)
        if stop < len(ch) or (crash and s.rnd.random() < .5): return
        for n in gone:
            r = s.rows.get(n)
            if r and not r['dirty']: s.rows.pop(n)
            elif r: r['tag'] = None; r['base'] = None
        s.token = tok
    def new_generation(s): 
        if s.gen != s.c.gen:                                                 # iCloud was emptied, and the person said "upload again"
            s.gen = s.c.gen; s.token = 0
            for r in s.rows.values(): r.update(tag=None, base=None, dirty=True, tried=[])
MOV = 'abcdefgh'
def history(args):
    seed, F, steps, ndev = args; rnd = random.Random(seed); cloud = Cloud(); D = [Device('ABC'[i], cloud, rnd, F) for i in range(ndev)]; now = 10_000_000; plays, dels, sets, facts, adds, rems, restores, made = [], [], [], set(), [], [], [], []; ngame = 0; DAY = 86400; wiped = reinstalled = False
    def games(d, alive=True): return [r['body'] for r in d.rows.values() if r['body']['kind'] == 'game' and not purged(r['body']) and (not alive or not r['body']['del']['on'])]
    def act(d):
        nonlocal ngame; x = rnd.random(); gs = games(d)
        if x < .12 or not gs:
            if rnd.random() < .15: i = 'imp' + rnd.choice('12'); log = ['m' + i, 'end']                          # the same file imported on two devices
            else: ngame += 1; i = f'g{ngame}'; log = []
            old = d.rows.get('game-' + i)
            if old:
                g = copy.deepcopy(old['body'])
                if purged(g): g = dict(kind='game', id=i, of=None, log=log, clock=[0, 0], lines=[], stamp=d.stamp(now)); 
                if 'del' not in g or g.get('del', {}).get('on', True): g['del'] = dict(on=False, at=d.stamp(now), seen=None); restores.append((g['of'] or i, g['del']['at']))
                d.put(g); plays.append((g['of'] or i, list(g['log']))); return
            d.put(dict(kind='game', id=i, of=None, log=log, clock=[0, 0], lines=[], stamp=d.stamp(now), **{'del': dict(on=False, at=[0, ''], seen=None)})); plays.append((i, log)); return
        g = copy.deepcopy(rnd.choice(gs)); L = g['of'] or g['id']
        if x < .55 and not (g['log'] and g['log'][-1].startswith('end')):
            y = rnd.random()
            if y < .75: g['log'] = g['log'] + [rnd.choice(MOV)]
            elif y < .9 and len(g['log']) >= 2: g['log'] = (g['log'] + ['<2']) if F != 'takeback shortens' else g['log'][:-2]
            else: g['log'] = g['log'] + [rnd.choice(['end resign w', 'end resign b', 'end agreed'])]
            g['clock'] = [rnd.randint(0, 9), rnd.randint(0, 9)]; g['stamp'] = d.stamp(now); d.put(g); plays.append((L, list(g['log']))); made.append((L, d.n, content(g)))
        elif x < .65: p = rnd.choice('12') + ''.join(rnd.choice('xyz') for _ in range(rnd.randint(1, 3))); g['lines'] = close(set(g['lines']) | {p}); adds.append((L, p)); d.put(g); made.append((L, d.n, content(g)))
        elif x < .69 and g['lines']: p = rnd.choice(g['lines']); g['lines'] = [l for l in g['lines'] if not l.startswith(p)]; rems.append((L, p)); d.put(g); made.append((L, d.n, content(g)))
        elif x < .76: g['del'] = dict(on=True, at=d.stamp(now), seen=content(g)); dels.append((L, list(g['log']), list(g['lines']), g['del']['at'], g['id'], d.n, set(d.held.get(L, ())))); d.put(g)
        elif x < .79:
            b = [q for q in games(d, False) if q['del']['on']]
            if b: g = copy.deepcopy(rnd.choice(b)); g['del'] = dict(on=False, at=d.stamp(now), seen=None); restores.append((g['of'] or g['id'], g['del']['at'])); d.put(g)
        elif x < .85: r = d.rows.get('review-' + g['id']); d.put(dict(kind='review', id=g['id'], engine=rnd.choice([1, 1, 1, 2]), size=rnd.choice([1, 3]), done=rnd.randint(1, 9)) if not r else merge_review(r['body'], dict(kind='review', id=g['id'], engine=rnd.choice([1, 1, 2]), size=rnd.choice([1, 3]), done=rnd.randint(1, 9))))
        elif x < .93: i = f'{d.n}{rnd.getrandbits(40):x}'; facts.add(i); d.put(dict(kind='fact', id=i, at=d.stamp(now)))
        else:
            r = d.rows.get('settings-settings'); v = copy.deepcopy(r['body']) if r else dict(kind='settings', id='settings', v={}); k = rnd.choice('pqr'); st = d.stamp(now); v['v'][k] = [rnd.randint(0, 99), st]; sets.append((k, st, v['v'][k][0])); d.put(v)
    def purge(d):
        for r in list(d.rows.values()):
            g = r['body']
            if g['kind'] == 'game' and not purged(g) and g['del']['on'] and g['del']['at'][0] + 30 * DAY < now + d.skew: d.put(dict(kind='game', id=g['id'], of=g['of'], purged=True, **{'del': g['del']}))
    for _ in range(steps):
        now += rnd.choice([5, 60, 3600, DAY, 20 * DAY]) if rnd.random() < .5 else 30; d = rnd.choice(D); x = rnd.random()
        if x < .62: act(d)
        elif x < .78: d.new_generation(); d.fetch(rnd.random() < .2); 
        elif x < .94: d.new_generation(); d.send(rnd.randint(1, 6), rnd.random() < .15, act)
        elif x < .97: purge(d); d.engine = set()                             # app restarts
        elif x < .98 and not reinstalled and not wiped and not any(r['dirty'] for r in d.rows.values()): reinstalled = True; d.wipe()
        elif x > .995 and not wiped and not reinstalled: wiped = True; cloud.r = {}; cloud.gone = {}; cloud.gen += 1
    for rounds in range(60):                                                 # everyone comes online and nothing new happens
        for d in D: d.new_generation(); d.fetch(False); d.send(999, False)
        if all(not r['dirty'] for d in D for r in d.rows.values()) and all(d.token == cloud.seq for d in D): break
    bad = []
    if F == 'only the engine remembers unsent' and rounds == 59: bad.append('never finished')
    elif rounds == 59: bad.append('never finished')
    views = [{n: dig(r['body']) for n, r in d.rows.items()} for d in D]
    if any(v != views[0] for v in views): bad.append('devices differ')
    fin = [r['body'] for r in D[0].rows.values()]; G = collections.defaultdict(list)
    for g in fin:
        if g['kind'] == 'game': G[g['of'] or g['id']].append(g)
    for L, log in plays:
        if any(not purged(g) and prefix(log, g['log']) for g in G[L]): continue
        if any(q[0] == L and prefix(log, q[1]) for q in dels): continue
        bad.append('moves lost'); break
    for L, gs in G.items():
        live = [g['log'] for g in gs if not purged(g)]
        if any(i != j and prefix(a, b) for i, a in enumerate(live) for j, b in enumerate(live)): bad.append('needless copy'); break
    if not wiped:
        for L, p in adds:
            if any(q == L and p.startswith(r) for q, r in rems) or any(q == L for q, *_ in dels): continue
            if not any(not purged(g) and p in g['lines'] for g in G[L]): bad.append('line lost'); break
        for L, p in rems:
            if any(q == L and (a.startswith(p)) and k > 0 for k, (q, a) in enumerate([z for z in adds])) and sum(q == L and a.startswith(p) for q, a in adds) > 1: continue
            if ndev == 2 and any(not purged(g) and p in g['lines'] for g in G[L]) and len(G[L]) == 1: bad.append('removed line came back'); break
    for L, log, lines, at, gid, who, knew in dels:
        if any(q == L and w != who and c not in knew for q, w, c in made): continue                         # another device had worked on it unseen
        for g in G[L]:
            if g['id'] == gid and not purged(g) and g['log'] == log and sorted(g['lines']) == sorted(lines) and not g['del']['on'] and not any(q == L and tuple(t) > tuple(at) for q, t in restores): bad.append('deletion forgotten'); break
    want = {}
    for k, st, v in sets: want[k] = max(want.get(k, ([0, ''], None)), (st, v), key=lambda y: tuple(y[0]))
    have = next((g['v'] for g in fin if g['kind'] == 'settings'), {})
    if any(have.get(k, [None])[0] != v for k, (_, v) in want.items()): bad.append('setting wrong')
    if {g['id'] for g in fin if g['kind'] == 'fact'} != facts: bad.append('puzzle result lost')
    return seed, bad, rounds, sum(len(g) - 1 for g in G.values() if g), len(plays), len(dels)
if __name__ == '__main__':
    n, steps, W = int(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3]); which = sys.argv[4:] or [None] + FAULTS
    with Pool(W) as P:
        for F in which:
            F = None if F in (None, 'none') else F
            for nd in ((2, 3) if F is None else (2,)):
                R = P.map(history, [(s, F, steps, nd) for s in range(n)], chunksize=100); B = [r for r in R if r[1]]; c = collections.Counter(x for r in B for x in set(r[1]))
                print(f"{F or 'the rules as designed':38s} {nd} devices, {n} histories, {sum(r[4] for r in R)} saved game changes, {sum(r[5] for r in R)} deletions, {sum(r[3] for r in R)} second versions: {len(B)} histories went wrong {dict(c)}" + (f"  e.g. seed {B[0][0]}" if B else ''), flush=True)
