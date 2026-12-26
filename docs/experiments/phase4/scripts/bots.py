# Do the public Maia-3 bots draw moves by chance or play their top choice? Reads recent public games, keeps only moves, colours and ratings.
import sys, json, subprocess, time, math; sys.path.insert(0, sys.argv[1]); import torch, chess, maia
torch.set_grad_enabled(False); dev = 'mps'; m = maia.Maia(sys.argv[2]).eval().to(dev); per = int(sys.argv[3]); TS = [.2, .3, .4, .5, .6, .7, .8, .9, 1.0, 1.1, 1.2, 1.4]
def games(level):
    r = subprocess.run(['curl', '-s', '-m', '40', '-A', 'curl/8', '-H', 'Accept: application/x-ndjson', f'https://lichess.org/api/games/user/maia3-79m_{level}?max={per}&perfType=blitz,rapid&rated=true'], capture_output=True, text=True).stdout
    for l in r.splitlines():
        try: d = json.loads(l)
        except ValueError: continue
        if d.get('variant') != 'standard' or 'initialFen' in d or not d.get('moves'): continue
        P = d['players']; w = P['white'].get('user', {}).get('id', '') == f'maia3-79m_{level}'
        yield w, P['white'].get('rating'), P['black'].get('rating'), d['moves'].split()
def run(rows):   # rows: tokens, me, opp
    out = []
    for i in range(0, len(rows), 256):
        c = rows[i:i + 256]; p, _, _ = m(torch.stack([r[0] for r in c]).to(dev), torch.tensor([float(r[1]) for r in c]).to(dev), torch.tensor([float(r[2]) for r in c]).to(dev)); out += list(p.float().cpu())
    return out
def score(rows, name):
    L = run(rows); n = len(rows); hit = exp = 0; ll = [0.0] * len(TS)
    for r, l in zip(rows, L):
        x = l[r[3]]; q = torch.softmax(x, 0); hit += int(x.argmax()) == r[4]; exp += float(q.max())
        for k, t in enumerate(TS): ll[k] += float(torch.log_softmax(x / t, 0)[r[4]])
    k = max(range(len(TS)), key=lambda k: ll[k]); se = 100 * math.sqrt(hit / n * (1 - hit / n) / n)
    print(f'{name:34s} {n:5d} moves  top choice played {100*hit/n:5.1f}% ± {se:.1f}  (by chance: {100*exp/n:.1f}%)  best-fitting temperature {TS[k]}  loss per move {-ll[k]/n:.3f} (at 1.0: {-ll[TS.index(1.0)]/n:.3f})', flush=True)
for level in map(int, sys.argv[4].split(',')):
    G = list(games(level)); time.sleep(1); bot = {'opp=setting': [], 'opp=their rating': [], 'no history': []}; ppl = []
    for w, rw, rb, mv in G:
        b = chess.Board(); h = [maia.planes(b)]; other = rb if w else rw
        for i, s in enumerate(mv):
            try: x = b.parse_san(s)
            except ValueError: break
            ls = list(b.legal_moves)
            if i >= 12 and len(ls) > 1:
                t = torch.cat([h[0]] * (8 - len(h)) + h, 1); ix = torch.tensor([maia.index(b, y) for y in ls]); k = ls.index(x)
                if b.turn == w: bot['opp=setting'].append((t, level, level, ix, k)); bot['opp=their rating'].append((t, level, other or level, ix, k)); bot['no history'].append((torch.cat([h[-1]] * 8, 1), level, level, ix, k))
                elif other: ppl.append((t, other, level, ix, k))
            b.push(x); h = (h + [maia.planes(b)])[-8:]
    print(f'== bot at setting {level}: {len(G)} games')
    for n, r in bot.items():
        if r: score(r, 'bot, ' + n)
    if ppl: score(ppl, 'people playing against it')
