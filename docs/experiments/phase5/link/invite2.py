# Which game is open between the two devices: invitations to a new game or to go on with an unfinished one, answers, withdrawals, "Finish later",
# lost connections and restarts at any moment. In the end both must agree on what is open, and nobody may be put back into a game they left.
import sys, random, heapq, collections
from multiprocessing import Pool
FAULTS = ['invitations survive a break', 'withdrawn is not remembered', 'withdrawn is forgotten at a restart', 'the iPhone creates games too', 'open game not sent again', 'late yes still counts',
          'the open game is forgotten at a restart', 'the invitation is not named again', 'a left game can be reopened by an old answer']
class World:
    def __init__(w, seed): w.r = random.Random(seed); w.t = 0; w.q = []; w.k = 0; w.conn = 0; w.up = False; w.bad = []; w.withdrawn = set(); w.left = {}; w.opened = {}; w.both = {}; w.log = []; w.ended = set(); w.n = collections.Counter()
    def at(w, dt, f, *a): w.k += 1; heapq.heappush(w.q, (w.t + dt, w.k, f, a))
    def run(w, until):
        while w.q and w.q[0][0] <= until: w.t, _, f, a = heapq.heappop(w.q); f(*a); w.watch()
        w.t = until
    def watch(w):
        m, p = w.m, w.p
        if m.live and p.live and m.open and m.open == p.open: w.both[m.open] = w.t
class Dev:
    def __init__(s, w, mac, F): s.w, s.mac, s.F, s.name = w, mac, F, 'Mac' if mac else 'iPhone'; s.games = {}; s.over = set(); s.open = s.last = s.inv = None; s.dropped = set(); s.count = 0; s.arrive = 0; s.ready = 0; s.link = None; s.boot()
    def boot(s):                                                                                     # what a restart leaves: games that have a move, which one is open, the numbers of withdrawn invitations
        s.link = None; s.live = False; s.mine = s.shown = None; s.games = {g: n for g, n in s.games.items() if n}
        if s.F == 'withdrawn is forgotten at a restart': s.dropped = set()
        if s.open not in s.games or s.F == 'the open game is forgotten at a restart': s.open = None
        if s.last not in s.games: s.last = None
    def say(s, *a): s.w.log.append((s.w.t, s.name) + a)
    def send(s, **m):
        if s.link is None: return
        w, c = s.w, s.link; s.arrive = max(s.arrive, w.t + w.r.choice([2, 20, 100, 400])); w.at(s.arrive - w.t, lambda: s.other.get(c, m) if w.conn == c and w.up else None)
    def version(s, g): return dict(id=g, n=s.games[g], over=g in s.over) if g in s.games else None
    def joined(s, c):
        if s.F != 'invitations survive a break': s.mine = s.shown = None
        s.link = s.ready = c; s.arrive = s.w.t; s.live = False
        if not s.mac: s.send(k='mine', game=s.version(s.last))      # its latest game with the Mac
    def lost(s):
        s.link = None; s.live = False
        if s.F != 'invitations survive a break': s.mine = s.shown = None
    def settle(s, v):                                                                                # the Mac brings the iPhone's version of a game together with its own
        if v is None: return
        g = v['id']
        if g in s.games: s.games[g] = max(s.games[g], v['n'])
        else: s.games[g] = v['n']; s.w.n['taken over'] += 1
        if v['over']: s.over.add(g)
    def begin(s, inv, v):                                                                            # the Mac opens a game: a new one, or one to go on with
        if v: s.settle(v); g = v['id']
        else: s.count += 1; g = f'{s.name[0]}{s.count}'; s.games[g] = 0
        s.mine = s.shown = None
        if g not in s.games or g in s.over: s.send(k='game', game=s.version(g), open=False, inv=inv); return
        s.open = s.last = g; s.inv = inv; s.live = True; s.w.opened[g] = s.w.t; s.w.n['begun' if not v else 'gone on with'] += 1; s.say('opens', g, inv); s.send(k='game', game=s.version(g), open=True, inv=inv)
    def get(s, c, m):
        if s.link != c: s.w.at(20, s.get, c, m) if s.w.conn == c and s.w.up and s.ready < c else None; return      # the other side is still opening the connection: its system keeps the message
        k = m['k']; inv = m.get('inv')
        if k == 'mine':                                                                              # after every new connection the Mac settles, then answers with what is open
            v = m['game']; s.settle(v)
            if s.F == 'open game not sent again': s.live = bool(s.open); return
            g = s.open or (v and v['id']); s.live = bool(s.open); s.send(k='game', game=s.version(g) if g else None, open=bool(s.open), inv=s.inv if s.open and s.F != 'the invitation is not named again' else None)
        elif k == 'game':
            v = m['game']
            if v and inv in s.dropped and m['open'] and s.F != 'withdrawn is not remembered': s.send(k='leave', id=v['id']); s.say('refuses', v['id'], inv); return      # withdrawn in the same moment
            if v: s.games[v['id']] = v['n']; s.last = v['id']; v['over'] and s.over.add(v['id'])
            s.open = v['id'] if v and m['open'] else None; s.inv = inv if s.open else None; s.live = s.open is not None; s.mine = s.shown = None; s.say('shows', s.open)
        elif k == 'invite':
            if not s.open: s.shown = (inv, m['game'])
        elif k == 'withdraw':
            if s.shown and s.shown[0] == inv: s.shown = None
        elif k == 'no':
            if s.mine and s.mine[0] == inv: s.mine = None
        elif k == 'yes':
            if s.mine and s.mine[0] == inv and not s.open or s.F == 'late yes still counts': g = s.mine[1] if s.mine else None; s.begin(inv, m['game'] or (s.version(g) if g else None))
        elif k == 'leave':
            if s.open == m['id']: s.open = None; s.live = False; s.say('closes', m['id'])
            if not s.games.get(m['id'], 1): s.games.pop(m['id'])                                       # a game without a move is thrown away
        elif k == 'made':
            if s.open == m['id'] and m['n'] == s.games[m['id']]: s.games[m['id']] += 1; s.send(k='played', id=m['id'], n=m['n'])
        elif k == 'played':
            if s.open == m['id']: s.games[m['id']] = m['n'] + 1
        elif k == 'end':
            s.open = None if s.open == m['id'] else s.open; s.live = bool(s.open); s.finish(m['id'])
    def leave(s):                                                                                    # Finish later, also while the connection is away or only just back
        g = s.open; s.w.left[g] = s.w.t; s.open = None; s.live = False; s.say('leaves', g)
        if s.F != 'a left game can be reopened by an old answer': s.dropped.add(s.inv)
        s.send(k='leave', id=g); s.games.get(g, 1) or s.games.pop(g)
    def finish(s, g): s.w.ended.add(g); s.over.add(g) if s.games.get(g) else s.games.pop(g, None)                         # a game that ends without a move isn't kept
    def act(s):
        r, w = s.w.r, s.w
        if s.open and s.live and s.link is not None:
            x = r.random()
            if x < .5: g = s.open; s.send(k='played' if s.mac else 'made', id=g, n=s.games[g]); s.games[g] += s.mac
            elif x < .6: s.leave()
            elif x < .63 and s.mac: g = s.open; s.open = None; s.live = False; s.send(k='end', id=g); s.finish(g)
            return
        if s.open and r.random() < .1: s.leave(); return
        if s.link is None or s.open: return
        if s.shown and r.random() < .6:
            (inv, v), s.shown = s.shown, None; s.say('accepts', inv)
            if s.mac or s.F == 'the iPhone creates games too': s.begin(inv, v)
            else: s.send(k='yes', inv=inv, game=s.version(v['id']) if v else None)
        elif s.shown and r.random() < .3: s.send(k='no', inv=s.shown[0]); s.shown = None
        elif s.mine and r.random() < .3: s.send(k='withdraw', inv=s.mine[0]); s.dropped.add(s.mine[0]); w.withdrawn.add(s.mine[0]); s.say('withdraws', s.mine[0]); s.mine = None
        elif not s.mine and r.random() < .5:
            old = [g for g, n in s.games.items() if n and g not in s.over]; g = r.choice(old) if old and r.random() < .5 else None; s.count += 1; i = f'{s.name[0].lower()}{w.t}'; s.mine = (i, g); s.say('invites', i, g); s.send(k='invite', inv=i, game=s.version(g) if g else None)
def play(job):
    seed, F, tell = job; w = World(seed); r = w.r; m, p = w.m, w.p = Dev(w, True, F), Dev(w, False, F); m.other, p.other = p, m; stop = [False]; dead = {}
    def person(d):
        if not stop[0]: d.act(); w.at(r.choice([200, 700, 2500]), person, d)
    def join():
        if not w.up: w.conn += 1; w.up = True; c = w.conn; [w.at(r.randint(0, 60), lambda d=d: d.joined(c) if w.conn == c and w.up else None) for d in (m, p)]
    def cut():
        if stop[0]: return
        if w.up:
            w.up = False; [w.at(r.randint(0, 6000), lambda d=d, c=w.conn: d.lost() if d.link == c else None) for d in (m, p)]
            if r.random() < .3:
                d = r.choice((m, p)); d.say('restarts')
                for g, n in d.games.items():
                    if not n: dead[g] = 1                                                               # nobody has moved in it: it isn't kept
                d.boot()
        w.at(r.choice([500, 4000, 9000]), join); w.at(int(r.expovariate(1 / 9000)) + 500, cut)
    w.at(0, join); w.at(3000, cut); person(m); person(p); w.run(120000); stop[0] = True; w.run(140000); w.up = False; m.lost(); p.lost(); join(); w.run(200000); bad = []
    if m.open != p.open: bad.append('different game open')
    if m.open and m.open == p.open and m.games.get(m.open) != p.games.get(p.open): bad.append('open game differs')
    for g in {m.open, p.open} - {None}:
        if w.left.get(g, -1) > w.opened.get(g, -1): bad.append('back in a game that was left')
        if m.open == g and p.open == g and g in m.over | p.over: bad.append('finished game open')
    for g, t in w.both.items():                                                                       # a game both had open and nobody left or finished is still open
        if t > w.left.get(g, -1) and g not in w.ended and g not in dead and m.open != g and t >= max(w.both.values()): bad.append('open game closed by itself')
    for d in (m, p):
        if d.last and d.other.last is None and d.open == d.last: bad.append('only one has the game')
    k = {x[3]: x[4] for x in w.log if x[1:3] == ('Mac', 'opens')}                                     # the last time each game was opened: from which invitation?
    if any(inv in w.withdrawn and (m.open == g or not m.games.get(g, 1)) for g, inv in k.items()): bad.append('game from a withdrawn invitation')
    c = collections.Counter(x[4] for x in w.log if x[2] == 'opens')
    if c and max(c.values()) > 1: bad.append('two games from one invitation')
    if tell: [print(x) for x in w.log]; print('withdrawn', w.withdrawn, '| left', w.left, '| opened', w.opened, '| both', w.both); print('Mac', m.open, m.games, m.over, '| iPhone', p.open, p.games, p.over)
    return bad, len(m.games), dict(w.n)
if __name__ == '__main__':
    if sys.argv[1] == 'show': print(play((int(sys.argv[2]), sys.argv[3] if len(sys.argv) > 3 else None, True))); sys.exit()
    n, W = int(sys.argv[1]), int(sys.argv[2]); which = sys.argv[3:] or ['none'] + FAULTS
    with Pool(W) as P:
        for F in which:
            R = P.map(play, [(k, None if F == 'none' else F, False) for k in range(n)], 50); C = collections.Counter(b for x in R for b in x[0]); N = collections.Counter()
            for x in R: N.update(x[2])
            print(f'{"the rules as designed" if F == "none" else F:40s} {n} evenings, {sum(x[1] for x in R)} games; WRONG {sum(bool(x[0]) for x in R)} {dict(C)} first {[k for k, x in enumerate(R) if x[0]][:4]} {dict(N) if F == "none" else ""}', flush=True)
