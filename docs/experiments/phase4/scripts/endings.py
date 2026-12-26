# Maia-3 against itself, whole games: when one side is far ahead, does it win, and if not, how does the game end?
import sys, time, collections; sys.path.insert(0, sys.argv[1]); import torch, chess, maia
torch.set_grad_enabled(False); torch.manual_seed(7); m = maia.Maia(sys.argv[2]).eval().to('mps'); LV = [int(x) for x in sys.argv[3].split(',')]; N = int(sys.argv[4]); LIMIT = float(sys.argv[5]); RULE = len(sys.argv) > 6; V = {1: 1, 2: 3, 3: 3, 4: 5, 5: 9, 6: 0}
def lead(b): return sum(V[p.piece_type] * (1 if p.color else -1) for p in b.piece_map().values())
G = [dict(b=chess.Board(), l=l, far=0, side=None) for l in LV for _ in range(N)]; done = []; t0 = time.time()
for g in G: g['h'] = [maia.planes(g['b'])]
while G and time.time() - t0 < LIMIT:
    x = torch.stack([torch.cat([g['h'][0]] * (8 - len(g['h'])) + g['h'], 1) for g in G]).to('mps'); r = torch.tensor([float(g['l']) for g in G]).to('mps'); p = m(x, r, r)[0].float().cpu(); rest = []
    for g, l in zip(G, p):
        b = g['b']; mv = list(b.legal_moves); q = torch.softmax(l[[maia.index(b, y) for y in mv]], 0)
        if RULE and lead(b) * (1 if b.turn else -1) >= 5:   # far ahead: leave out moves that stalemate at once or repeat the position a third time
            for j, y in enumerate(mv):
                b.push(y); bad = b.is_stalemate() or b.is_repetition(3); b.pop()
                if bad: q[j] = 0
            if float(q.sum()) <= 0: q = torch.softmax(l[[maia.index(b, y) for y in mv]], 0)
        k = int(torch.multinomial(q, 1)); b.push(mv[k]); g['h'] = (g['h'] + [maia.planes(b)])[-8:]; d = lead(b)
        g['far'] = g['far'] + 1 if abs(d) >= 5 and g.get('sg') == (d > 0) else int(abs(d) >= 5); g['sg'] = d > 0
        if g['far'] >= 6 and g['side'] is None: g['side'] = d > 0
        n = len(b.move_stack); o = b.outcome(claim_draw=n > 20 and b.halfmove_clock >= 8)
        if o is None and n >= 400: done.append((g, 'still going after 200 moves', None)); continue
        if o is None: rest.append(g); continue
        done.append((g, o.termination.name.lower(), o.winner))
    G = rest
print(f'{len(done)} games finished in {time.time()-t0:.0f} s, {len(G)} unfinished')
for l in LV:
    D = [d for d in done if d[0]['l'] == l]; A = [d for d in D if d[0]['side'] is not None]; w = sum(d[2] == d[0]['side'] for d in A); lost = sum(d[2] is not None and d[2] != d[0]['side'] for d in A); how = collections.Counter(d[1] for d in A if d[2] is None)
    print(f'setting {l}: {len(D)} games; one side at least five pawns ahead for six half-moves in {len(A)}: it won {w} ({100*w/max(1,len(A)):.0f}%), lost {lost}, drew {len(A)-w-lost}: {dict(how)}')
