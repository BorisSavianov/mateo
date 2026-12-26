# Turns the first part of a public Lichess month file into a compact list: ratings, result, how it ended, moves, clocks, scores.
import re, sys, os, pickle, collections
from multiprocessing import Pool
src, out = sys.argv[1], sys.argv[2]; size = os.path.getsize(src); W = 8
H = re.compile(r'^\[(\w+) "(.*)"\]$', re.M); MOVE = re.compile(r'(?:\d+\.+\s*)?([KQRBNa-hO][^\s{}]*)\s*((?:\{[^}]*\}\s*)*)'); CLK = re.compile(r'%clk (\d+):(\d+):(\d+)'); EV = re.compile(r'%eval ([^\]]+)\]')
def games(a, b):
    with open(src, 'rb') as f:
        f.seek(a)
        if a: 
            while True:
                p = f.tell(); l = f.readline()
                if not l or l.startswith(b'[Event '): f.seek(p); break
        buf = []
        while True:
            p = f.tell(); l = f.readline()
            if not l: break
            if l.startswith(b'[Event ') and buf:
                yield b''.join(buf).decode('utf-8', 'replace'); buf = []
                if p >= b: return
            buf.append(l)
def work(k):
    a, b = size * k // W, size * (k + 1) // W; R = []; c = collections.Counter()
    for g in games(a, b):
        h = dict(H.findall(g)); e = h.get('Event', ''); kind = next((x for x in ('UltraBullet', 'Bullet', 'Blitz', 'Rapid', 'Classical', 'Correspondence') if x.lower() in e.lower()), '?'); c[kind] += 1
        if kind not in ('Blitz', 'Rapid', 'Classical'): continue
        try: w, bl = int(h['WhiteElo']), int(h['BlackElo'])
        except Exception: continue
        body = g.split('\n\n', 1)[1] if '\n\n' in g else ''; body = re.sub(r'\s(1-0|0-1|1/2-1/2|\*)\s*$', '', body.rstrip()); sans, clk, ev, of = [], [], [], []
        for s, cm in MOVE.findall(body):
            sans.append(s.rstrip('?!')); m = CLK.search(cm or ''); clk.append(int(m[1]) * 3600 + int(m[2]) * 60 + int(m[3]) if m else None); m = EV.search(cm or ''); ev.append(m[1] if m else None)
            if 'offers draw' in (cm or ''): of.append((len(sans), 'w' if 'White offers' in cm else 'b'))
        R.append(dict(id=h.get('Site', '')[-8:], k=kind[0], w=w, b=bl, r=h.get('Result'), t=h.get('Termination'), tc=h.get('TimeControl'), eco=h.get('ECO'), op=h.get('Opening'), bot=('BOT' in (h.get('WhiteTitle', '') + h.get('BlackTitle', ''))), s=sans, c=clk, e=ev if any(ev) else None, o=of))
    return R, c
if __name__ == '__main__':
    with Pool(W) as p: parts = p.map(work, range(W))
    R = [g for r, _ in parts for g in r]; c = sum((x for _, x in parts), collections.Counter()); pickle.dump(R, open(out, 'wb')); print('all', c, 'kept', len(R))
    for k in 'BRC':
        S = [g for g in R if g['k'] == k]; print(k, len(S), 'with scores', sum(g['e'] is not None for g in S), 'terminations', collections.Counter(g['t'] for g in S).most_common(5), 'results', collections.Counter(g['r'] for g in S).most_common(4))
        b = collections.Counter((g['w'] + g['b']) // 2 // 200 * 200 for g in S); print('   average rating bands', sorted(b.items()))
