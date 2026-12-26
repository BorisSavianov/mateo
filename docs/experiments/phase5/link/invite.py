# Inviting your other device: both may invite, answer, withdraw, lose the connection or restart at any moment. In the end both must have the same games.
import sys, random, heapq, collections
FAULTS = ['both invitations count', 'invitations survive a break', 'withdrawn is not remembered', 'the iPhone creates games too', 'open game not sent again', 'late yes still counts']
class World:
    def __init__(w, seed): w.r = random.Random(seed); w.t = 0; w.q = []; w.k = 0; w.conn = 0; w.up = False
    def at(w, dt, f, *a): w.k += 1; heapq.heappush(w.q, (w.t + dt, w.k, f, a))
    def run(w, until):
        while w.q and w.q[0][0] <= until: w.t, _, f, a = heapq.heappop(w.q); f(*a)
class Dev:
    def __init__(s, w, mac, F): s.w, s.mac, s.F = w, mac, F; s.games = {}; s.open = s.last = None; s.count = 0; s.arrive = 0; s.ready = 0; s.boot()
    def boot(s): s.link = None; s.mine = None; s.shown = None; s.agreed = None; s.dropped = set()
    def send(s, **m):
        if s.link is None: return
        w, c = s.w, s.link; s.arrive = max(s.arrive, w.t + w.r.choice([2, 20, 100, 400])); w.at(s.arrive - w.t, lambda: s.other.get(c, m) if w.conn == c and w.up else None)
    def joined(s, c):
        if s.F != 'invitations survive a break': s.lapse()
        s.link = s.ready = c; s.arrive = s.w.t
        if s.mac and s.last in s.games and s.F != 'open game not sent again': s.send(k='state', game=s.last, inv=s.games[s.last], over=s.open != s.last)
    def lapse(s): s.mine = s.shown = None
    def lost(s): s.link = None; s.F != 'invitations survive a break' and s.lapse()
    def create(s, inv): s.count += 1; g = f'{"M" if s.mac else "P"}{s.count}'; s.games[g] = inv; s.open = s.last = g; s.lapse(); s.send(k='state', game=g, inv=inv, over=False)
    def get(s, c, m):
        if s.link != c: s.w.at(20, s.get, c, m) if s.w.conn == c and s.w.up and s.ready < c else None; return      # the other side is still opening the connection: its system keeps the message
        k = m['k']
        if k == 'invite':
            if s.open: s.send(k='no', inv=m['inv']); return
            if s.mine and s.mac and s.F != 'both invitations count': return                          # the Mac's own invitation counts
            if s.mine and s.F != 'both invitations count': s.mine = None                            # the iPhone gives way
            s.shown = m['inv']
        elif k == 'withdraw':
            if s.shown == m['inv']: s.shown = None
        elif k == 'no':
            if s.mine == m['inv']: s.mine = None
        elif k == 'yes':
            if s.mine == m['inv'] and not s.open or s.F == 'late yes still counts': s.create(m['inv'])
            else: s.send(k='gone', inv=m['inv'])
        elif k == 'gone':
            if s.agreed == m['inv']: s.agreed = None
        elif k == 'state':
            if m['inv'] in s.dropped and s.F != 'withdrawn is not remembered' and m['game'] not in s.games: s.send(k='leave', game=m['game']); return       # withdrawn in the same moment: a game without a move is thrown away again
            s.games[m['game']] = m['inv']; s.open = None if m['over'] else m['game']; s.lapse()
        elif k == 'leave':
            if m['game'] in s.games: s.games.pop(m['game']); s.open = None if s.open == m['game'] else s.open
    def act(s):
        r = s.w.r
        if s.link is None or s.open: return
        if s.shown:
            if r.random() < .6:
                inv, s.shown = s.shown, None; s.agreed = inv
                if s.mac or s.F == 'the iPhone creates games too': s.create(inv)
                else: s.send(k='yes', inv=inv)
            else: s.send(k='no', inv=s.shown); s.shown = None
        elif s.mine:
            if r.random() < .3: s.send(k='withdraw', inv=s.mine); s.dropped.add(s.mine); s.w.withdrawn.append((s.w.t, s.mine)); s.mine = None
        elif r.random() < .5: s.count += 1; s.mine = f'{"m" if s.mac else "p"}{s.w.t}'; s.send(k='invite', inv=s.mine)
def play(seed, F):
    w = World(seed); r = w.r; w.withdrawn = []; m, p = Dev(w, True, F), Dev(w, False, F); m.other, p.other = p, m; stop = [False]
    def person(d):
        if not stop[0]: d.act(); w.at(r.choice([200, 700, 2500]), person, d)
    def finish():                                                                                   # a game that both have is played and ends, so new ones can begin
        if not stop[0]:
            if m.open and m.open == p.open and m.last in m.games and r.random() < .7: m.open = None; m.send(k='state', game=m.last, inv=m.games[m.last], over=True)       # the game is played and ends; the Mac says so
            w.at(3000, finish)
    def join():
        if not w.up: w.conn += 1; w.up = True; c = w.conn; [w.at(r.randint(0, 60), lambda d=d: d.joined(c) if w.conn == c and w.up else None) for d in (m, p)]
    def cut():
        if stop[0]: return
        if w.up:
            w.up = False; [w.at(r.randint(0, 6000), lambda d=d, c=w.conn: d.lost() if d.link == c else None) for d in (m, p)]
            if r.random() < .3: r.choice((m, p)).boot()
        w.at(r.choice([500, 4000, 9000]), join); w.at(int(r.expovariate(1 / 9000)) + 500, cut)
    w.at(0, join); w.at(3000, cut); person(m); person(p); w.at(3000, finish); w.run(120000); stop[0] = True; w.run(140000); w.up = False; join(); w.run(200000); bad = []
    if set(m.games) != set(p.games): bad.append('games differ')
    if m.open != p.open and (m.open in m.games or p.open in p.games): bad.append('different game open')
    if collections.Counter(m.games.values()).most_common(1) and collections.Counter(m.games.values()).most_common(1)[0][1] > 1: bad.append('two games from one invitation')
    if any(inv in {x for _, x in w.withdrawn} for inv in m.games.values()): bad.append('game from a withdrawn invitation')
    return bad, len(m.games)
n = int(sys.argv[1])
for F in [None] + FAULTS:
    C = collections.Counter(); W = 0; g = 0
    for k in range(n):
        b, c = play(k, F); C.update(b); W += bool(b); g += c
    print(f'{F or "the rules as designed":34s} {n} evenings, {g} games; WRONG {W} {dict(C)}', flush=True)
