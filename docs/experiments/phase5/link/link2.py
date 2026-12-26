# Two pretend devices play over a pretend connection: delays, breaks nobody notices at once, late messages from an old connection, restarts, power cuts that lose the last save.
import sys, random, heapq, collections, copy
from multiprocessing import Pool
FAULTS = ['moves carry no number', 'iPhone sends before saving', 'Mac answers before saving', 'no comparison after a break', 'offers carry no number', 'offers survive a break', 'the Mac measures both clocks', 'the Mac calls time for the iPhone',
          'clocks run on while apart', 'resignation dropped after a break', 'longer iPhone game refused', 'old connections still count', 'board stays open while apart', 'equal games keep the Mac\'s figure for the iPhone', 'the time of the last thought is always counted', 'a gap is ignored']
START = 300000; INC = 2000; SILENT = 6000; PING = 2000
def over(log): return bool(log) and (log[-1].startswith('end') or log[-1].endswith('#') or log[-1].endswith('='))
def turn(log): return len([e for e in log if not e.startswith('end')]) % 2                        # 0 White, 1 Black
def prefix(a, b): return len(a) <= len(b) and b[:len(a)] == a
class World:
    def __init__(w, seed, F, harsh=True): w.r = random.Random(seed); w.start = (15000, 60000, START)[seed % 3]; w.F = F; w.t = 0; w.q = []; w.k = 0; w.conn = 0; w.up = False; w.bad = []; w.stop = False; w.harsh = harsh; w.trace = []; w.offers = {}; w.made = []; w.lostbypower = set(); w.think = collections.defaultdict(int); w.gaps = []; w.copies = []; w.gone = []; w.n = collections.Counter()
    def apart_too_long(w, since): return any(min(b if b is not None else w.t, w.t) - max(a, since) > 25000 for a, b in w.gaps)       # seconds a clock may run on before the loss is noticed
    def at(w, dt, f, *a): w.k += 1; heapq.heappush(w.q, (w.t + dt, w.k, f, a))
    def run(w, until):
        while w.q and w.q[0][0] <= until:
            w.t, _, f, a = heapq.heappop(w.q); f(*a); w.steps = getattr(w, 'steps', 0) + 1
            if w.steps > 200000: w.bad.append('never settles'); break
        w.t = until
class Device:
    def __init__(s, w, name, mac, colour): s.w, s.name, s.mac, s.c = w, name, mac, colour; s.disk = dict(log=[], left=[w.start, w.start], marks=[]); s.old = copy.deepcopy(s.disk); s.other = None; s.count = 0; s.boot()
    def boot(s): s.log = list(s.disk['log']); s.left = list(s.disk['left']); s.marks = list(s.disk['marks']); s.link = None; s.live = False; s.since = None; s.heard = 0; s.mine = None; s.theirs = None; s.wait = False; s.arrive = 0; s.life = getattr(s, 'life', 0) + 1; s.unsaved = False
    def save(s): s.old = s.disk; s.disk = dict(log=list(s.log), left=list(s.left), marks=list(s.marks)); s.unsaved = False
    def say(s, *a): s.w.trace.append((s.w.t, s.name) + a)
    # connection -------------------------------------------------------------------------------------------------------
    def send(s, **m):
        w = s.w
        if s.link is None: return
        s.arrive = max(s.arrive, w.t + w.r.choice([2, 5, 20, 80, 300])); c = s.link; o = s.other
        def deliver():
            if w.conn == c and w.up and o.link != c and o.link is None: w.at(10, deliver)          # the other side is still opening the connection: its system keeps the message
            elif w.conn == c and w.up: o.get(c, m)
            elif w.harsh and w.r.random() < .25: w.at(w.r.randint(0, 4000), o.get, c, m)          # the connection broke while this was under way: usually lost, sometimes late
        w.at(s.arrive - w.t, deliver)
    def joined(s, c):
        s.halt('joined'); s.link = c; s.began = s.w.t; s.heard = s.w.t; s.arrive = s.w.t; s.live = False
        if s.w.F == 'no comparison after a break' and s.log: s.live = True; s.go(); return
        if not s.mac: s.send(k='state', log=list(s.log), left=s.left[s.c], marks=list(s.marks))    # the iPhone tells what it has; the Mac settles it and answers with the official game
    def halt(s, why):                                                                              # the link is gone: stop the clock in hand, close the board, forget offers
        if s.live: s.say('stops', why)
        if s.w.F != 'clocks run on while apart': s.pay()
        s.live = s.live and s.w.F == 'board stays open while apart'; s.link = None; s.wait = False
        if s.w.F != 'offers survive a break': s.mine = s.theirs = None
        if s.log: s.save()
    def beat(s, life):
        if life != s.life: return
        if s.link is not None:
            s.send(k='ping', n=len(s.log))
            if s.w.t - s.heard > SILENT: s.halt('silence')
            elif not s.live and s.w.t - s.began > SILENT and s.w.F != 'no comparison after a break': s.halt('no answer'); s.w.n['no answer'] += 1
        s.w.at(PING, s.beat, life)
    # clocks: each device owns the clock of the person holding it --------------------------------------------------------------
    def go(s):
        if s.live and not over(s.log) and turn(s.log) == s.c and s.log and s.since is None: s.since = s.w.t; s.w.at(s.left[s.c] + 1, s.flag, s.life, len(s.log))
    def pay(s, inc=0):
        if s.since is not None and s.w.apart_too_long(s.since): (s.w.bad.append('clock ran while apart'), s.say('RAN ON', s.since, s.w.gaps[-3:]))
        if s.since is not None: d = s.w.t - s.since; s.left[s.c] = max(0, s.left[s.c] - d); s.w.think[s.c] += d; s.since = None
        s.left[s.c] += inc
    def flag(s, life, n):
        if life != s.life or n != len(s.log) or s.since is None or over(s.log): return
        if s.left[s.c] - (s.w.t - s.since) > 0: s.w.at(s.left[s.c] - (s.w.t - s.since) + 1, s.flag, life, n); return
        s.pay(); s.add('end:time:%d' % s.c)
    # the game --------------------------------------------------------------------------------------------------------------
    def add(s, e):                                                                                 # an event made on this device
        s.log.append(e); s.marks.append(s.left[s.c]); s.say('makes', e, s.left); s.sent = s.w.t
        if s.mac and s.w.F == 'the Mac calls time for the iPhone': s.w.at(s.left[s.other.c] + 50, lambda n=len(s.log), l=s.life: n == len(s.log) and l == s.life and s.live and not over(s.log) and s.add('end:time:%d' % s.other.c))
        first = lambda: s.send(k='played', n=len(s.log) - 1, e=e, left=s.left[s.c]) if s.mac else s.send(k='made', n=len(s.log) - 1, e=e, left=s.left[s.c])
        if s.w.F == ('Mac answers before saving' if s.mac else 'iPhone sends before saving'): first(); s.unsaved = True; s.w.at(1500, lambda l=s.life: l == s.life and s.save())
        else: s.save(); first()
        s.mine = s.mine if not over(s.log) else None; s.theirs = None                                # my move answers the other side's offer
    def take(s, e, left, by):
        if (e.startswith('end') or over([e])) and s.w.F == 'the time of the last thought is always counted': s.pay()
        if e.startswith('end') or over([e]): s.since = None                                          # the game is over: a running clock stops, the time since the last move is not counted
        s.log.append(e); s.marks.append(left); s.left[by] = left; s.pend(e)
    def pend(s, e): s.save(); s.say('takes', e, list(s.left)); s.mine = None if not e.startswith('end') else s.mine
    def get(s, c, m):
        if c != s.link and s.w.F not in ('old connections still count', 'moves carry no number'): return
        if s.link is None: return
        s.heard = s.w.t; k = m['k']; w = s.w
        if k == 'ping':
            if s.live and m['n'] != len(s.log): s.odd = getattr(s, 'odd', 0) + 1
            else: s.odd = 0
            if s.odd >= 3: s.odd = 0; s.halt('different lengths'); w.n['length check'] += 1
        elif k == 'state': s.settle(m) if s.mac else s.adopt(m)
        elif k == 'made' and s.mac:                                                                 # the iPhone's own move, resignation or time
            e = m['e']
            if over(s.log): s.send(k='state', log=list(s.log), left=list(s.left), marks=list(s.marks)); return
            if m['n'] > len(s.log) and w.F not in ('moves carry no number', 'a gap is ignored'): w.n['gap'] += 1; s.halt('gap'); return           # an earlier event is missing: connect again and compare
            if e.startswith('end:resign') or (m['n'] == len(s.log) or w.F == 'moves carry no number') and turn(s.log) == s.other.c:
                if w.F == 'the Mac measures both clocks' and not e.startswith('end') and len(s.log) > 1: m = dict(m, left=max(0, s.left[s.other.c] - (w.t - s.sent)) + INC)
                s.take(e, m['left'], s.other.c); s.send(k='played', n=len(s.log) - 1, e=e, left=m['left']); s.go()
            else: s.send(k='state', log=list(s.log), left=list(s.left), marks=list(s.marks))
        elif k == 'played' and not s.mac:
            e = m['e']
            if m['n'] < len(s.log) and s.log[m['n']] == e: s.left[s.c] = m['left'] if w.F == 'the Mac measures both clocks' and turn(s.log) != s.c else s.left[s.c]; s.say('confirmed', e); return            # the Mac agrees with what is already here
            if m['n'] == len(s.log): s.take(e, m['left'], s.other.c if not e.startswith('end:resign:%d' % s.c) else s.c); s.go()
            elif prefix(s.log[:m['n']], s.log) and len(s.log) == m['n'] + 1:                         # the Mac's event came first: mine is void
                s.pay(); void = s.log.pop(); s.marks.pop(); w.n['void'] += 1; s.say('drops', void); s.take(e, m['left'], s.other.c); s.go()
                if void.startswith('end:resign') and not over(s.log): s.add(void)
        elif k == 'offer':
            ok = (m['n'] == len(s.log) or w.F == 'offers carry no number') and not over(s.log)
            if ok and s.mine is not None and s.mac: s.finish('end:agreed', m['id']); return         # both offered
            if ok: s.theirs = m['id']; s.say('sees offer', m['id'])
            else: s.send(k='no', id=m['id'])
        elif k == 'no':
            if s.mine == m['id']: s.mine = None
        elif k == 'yes' and s.mac:
            if over(s.log): return
            if s.mine is not None and (m['id'] == s.mine or w.F == 'offers carry no number'): s.finish('end:agreed', m['id'])
            elif w.F == 'offers carry no number': s.finish('end:agreed', m['id'])
            else: s.send(k='state', log=list(s.log), left=list(s.left), marks=list(s.marks))
    def finish(s, e, oid): s.pay(); s.w.offers.setdefault('agreed', []).append((oid, list(s.log))); s.add(e)
    def settle(s, m):                                                                               # the Mac, after every new connection
        a, b, w = s.log, m['log'], s.w; mc = s.other.c
        if prefix(a, b) and len(b) > len(a) and (len(b) == len(a) + 1 or w.F != 'longer iPhone game refused'): s.log = list(b); s.marks = list(m['marks']); w.n['iPhone was ahead by ' + ('one' if len(b) == len(a) + 1 else 'more')] += 1; s.left[mc] = m['left']; back = [x for k, x in enumerate(s.marks) if k >= len(a) and k % 2 == s.c and not b[k].startswith('end')]; s.left[s.c] = back[-1] if back else s.left[s.c]; s.save()          # moves the Mac had lost come back with their clock
        elif prefix(b, a):
            if len(a) == len(b) and w.F != 'equal games keep the Mac\'s figure for the iPhone': s.left[mc] = m['left']
            s.save()
        else:
            w.n['different'] += 1; last = b[-1]
            if last.startswith('end:resign') and not over(a) and w.F != 'resignation dropped after a break': s.left[mc] = m['left']; s.log.append(last); s.marks.append(m['left']); s.save()
            elif len(b) - next((k for k, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b))) > 1:
                w.n['more than one of its own dropped'] += 1
        s.send(k='state', log=list(s.log), left=list(s.left), marks=list(s.marks)); s.live = True; s.say('official', len(s.log), list(s.left)); s.go()
    def adopt(s, m):
        own = s.left[s.c]; same = len(m['log']) == len(s.log); s.pay()
        gone = [e for e in s.log if e not in m['log']]; s.w.n['void'] += len(gone)
        s.log = list(m['log']); s.marks = list(m['marks']); s.left = list(m['left']); s.live = True; s.save(); s.say('adopts', len(s.log), list(s.left), gone); s.go()
class Person:                                                                                       # somebody at a device
    def __init__(p, d): p.d = d; p.w = d.w; p.next()
    def next(p): p.w.at(p.w.r.choice([300, 1500, 5000, 12000]), p.act)
    def act(p):
        d, w, r = p.d, p.w, p.w.r
        if w.stop: return
        if d.live and not over(d.log) and (d.link is not None or w.F == 'board stays open while apart'):
            if d.theirs is not None and r.random() < .5:
                i, d.theirs = d.theirs, None
                if r.random() < .25:
                    w.offers.setdefault('accepted', []).append((i, d.name, list(d.log)))
                    if d.mac: d.finish('end:agreed', i)
                    else: d.send(k='yes', id=i); d.wait = True; w.at(3000, lambda: setattr(d, 'wait', False))
                else: d.send(k='no', id=i)
            elif r.random() < .06 and d.mine is None: d.count += 1; d.mine = f'{d.name}{d.life}-{d.count}'; w.offers[d.mine] = (d.name, list(d.log)); d.say('offers', d.mine); d.send(k='offer', id=d.mine, n=len(d.log))
            elif r.random() < .006: d.pay(); w.made.append((d.c, 'end:resign:%d' % d.c, list(d.log))); d.add('end:resign:%d' % d.c)
            elif turn(d.log) == d.c and not d.wait:
                d.count += 1; e = f'{"WB"[d.c]}{d.life}.{d.count}' + ('#' if r.random() < .008 else '=' if r.random() < .004 else ''); d.pay(INC if d.log else 0); w.made.append((d.c, e, list(d.log))); d.add(e)
        p.next()
def play(job, tell=None):
    seed, F, minutes = job; w = World(seed, F); r = w.r; mc = r.randint(0, 1); m, i = Device(w, 'Mac', True, mc), Device(w, 'iPhone', False, 1 - mc); m.other, i.other = i, m
    for d in (m, i): d.beat(d.life); Person(d)
    def join():
        if w.up: return
        w.conn += 1; w.up = True; w.gaps and w.gaps[-1].__setitem__(1, w.t); c = w.conn; w.n['connections'] += 1; first, second = (m, i) if r.random() < .5 else (i, m)
        def arrive(d):
            if w.conn == c and w.up: d.joined(c)
        w.at(0, arrive, first); w.at(r.randint(1, 60), arrive, second)
        if first is i: pass
    def cut():
        if not w.stop:
            if w.up: w.up = False; w.gaps.append([w.t, None]); w.at(r.choice([200, 3000, 9000, 30000]), join); w.n['breaks'] += 1; [w.at(r.randint(0, 200), d.halt, 'told') for d in (m, i) if r.random() < .3]
            w.at(int(r.expovariate(1 / 45000)), cut)
    def crash():
        if not w.stop:
            d = r.choice((m, i)); power = r.random() < .3; w.n['restarts'] += 1
            if power:
                lost = [e for e in d.disk['log'] if e not in d.old['log'] and e not in d.other.disk['log']]; w.lostbypower.update(lost); d.disk = copy.deepcopy(d.old)
            d.say('restarts', 'power cut' if power else ''); d.boot(); d.beat(d.life)
            if w.up: w.up = False; w.gaps.append([w.t, None])
            w.at(r.choice([1500, 6000]), join); w.at(int(r.expovariate(1 / 90000)), crash)
    def heal():                                                                                      # whoever has noticed a loss connects again
        if w.up and (m.link is None or i.link is None) and w.t - max(m.heard, i.heard) > 1500: w.up = False; w.gaps.append([w.t, None]); w.at(100, join)
        w.at(1000, heal)
    w.at(0, join); w.at(int(r.expovariate(1 / 45000)), cut); w.at(int(r.expovariate(1 / 90000)), crash); w.at(1000, heal); w.run(minutes * 60000); w.stop = True; w.run(minutes * 60000 + 60000); bad = []
    if m.log != i.log: bad.append('games differ')
    if m.log == i.log and m.left != i.left: bad.append('clocks differ')
    if m.log and m.log[-1].startswith('end:time') and w.think[int(m.log[-1][-1])] < w.start and not w.n['restarts']: bad.append('time called too early')
    bad += sorted(set(w.bad))
    moves = [e for e in m.log if not e.startswith('end')]
    if len(set(moves)) < len(moves): bad.append('move played twice')
    if any('WB'[k % 2] != e[0] for k, e in enumerate(moves)): bad.append('wrong turn')
    if any(over(m.log[:k + 1]) for k in range(len(m.log) - 1)): bad.append('went on after the end')
    for c, e, before in w.made:                                                                     # every move and resignation made on a board must be in the final game
        if e in m.log or e in w.lostbypower or any(e in c for c in w.copies): continue
        n = len(before)
        if len(m.log) > n and prefix(before, m.log) and m.log[n].startswith('end'): continue        # the game had just ended on the other device
        if e.startswith('end') and over(m.log): continue
        if any(x in w.lostbypower for x in before) and not any(e in c for c in w.gone): continue
        bad.append('move lost' if not e.startswith('end') else 'resignation lost'); break
    if any(e == 'end:agreed' for e in m.log):
        at = m.log.index('end:agreed'); ok = False
        for oid, name, seen in w.offers.get('accepted', []):
            if oid in w.offers and w.offers[oid][0] != name and prefix(w.offers[oid][1], seen) and prefix(seen, m.log[:at]) and at - len(w.offers[oid][1]) <= 1: ok = True
        both = [o for o in w.offers.items() if o[0] not in ('accepted', 'agreed') and prefix(o[1][1], m.log[:at]) and at - len(o[1][1]) <= 1]
        if not ok and len({o[1][0] for o in both}) < 2: bad.append('draw without a standing offer')
    for d in (m, i):                                                                                 # a clock loses what its owner really used, no more
        incs = max(0, len([e for e in moves if e[0] == 'WB'[d.c]]) - (1 if d.c == 0 else 0)) * INC; d.want = w.start + incs - w.think[d.c]; d.final = m.left[d.c]
        if not w.n['restarts'] and not w.n['void'] and m.log == i.log and d.want != d.final and not (d.want < 0 or d.final == 0) and not (m.log and m.log[-1].startswith('end')): bad.append('clock wrong')
        if m.log == i.log and d.final < d.want - 1 and not w.n['void']: bad.append('clock took too much')
    if tell: tell(w, m, i)
    return seed, bad, len(m.log), dict(w.n), over(m.log), (m.want - m.final, i.want - i.final)
if __name__ == '__main__':
    n, W, first = int(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3]); which = (sys.argv[4:] or ['none']) if sys.argv[4:] != ['ALL'] else ['none'] + FAULTS
    with Pool(W) as p:
        for F in which:
            out = p.map(play, [(first + k, None if F == 'none' else F, 6) for k in range(n)], 50); C = collections.Counter(b for o in out for b in o[1]); N = collections.Counter()
            for o in out: N.update(o[3])
            print(f"{'the rules as designed' if F == 'none' else F:38s} {n} games, {sum(o[2] for o in out)} events, {sum(o[4] for o in out)} finished; WRONG {sum(bool(o[1]) for o in out)} {dict(C)} first {[o[0] for o in out if o[1]][:4]} | {dict(N) if F == 'none' else ''}", flush=True)
