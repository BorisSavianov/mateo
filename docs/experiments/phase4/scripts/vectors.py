import sys; sys.path.insert(0, sys.argv[1]); import torch, chess, maia, numpy as np, random
torch.set_grad_enabled(False); torch.manual_seed(1); random.seed(1); w, out, n = sys.argv[2], sys.argv[3], int(sys.argv[4])
ms = {k: maia.Maia(f'{w}/maia3-{k}.pt').eval() for k in ('5m', '23m')}; T, E, L, R, fens = [], [], [], {k: ([], []) for k in ms}, []
while len(T) < n:
    b = chess.Board(); e = [float(random.choice(range(600, 2100, 100))) for _ in 'wb']
    while not b.is_game_over() and len(b.move_stack) < 160 and len(T) < n:
        t = maia.tokens(b); me, op = e[0 if b.turn else 1], e[1 if b.turn else 0]; mask = torch.zeros(4352, dtype=torch.bool); mv = {maia.index(b, m): m for m in b.legal_moves}; mask[list(mv)] = True
        p, v, _ = ms['5m'](t, torch.tensor([me]), torch.tensor([op]))
        if random.random() < .25:
            T.append(t[0].numpy()); E.append((me, op)); L.append(mask.numpy()); fens.append(b.fen()); R['5m'][0].append(p[0].numpy()); R['5m'][1].append(v[0].numpy())
            p2, v2, _ = ms['23m'](t, torch.tensor([me]), torch.tensor([op])); R['23m'][0].append(p2[0].numpy()); R['23m'][1].append(v2[0].numpy())
        q = torch.softmax(p[0].masked_fill(~mask, -1e9), 0); b.push(mv[int(torch.multinomial(q, 1))])
np.stack(T).astype(np.float32).tofile(f'{out}/tokens.bin'); np.array(E, np.float32).tofile(f'{out}/elos.bin'); np.stack(L).astype(np.uint8).tofile(f'{out}/legal.bin'); open(f'{out}/fens.txt', 'w').write('\n'.join(fens))
for k in R: np.stack(R[k][0]).astype(np.float32).tofile(f'{out}/ref-{k}-moves.bin'); np.stack(R[k][1]).astype(np.float32).tofile(f'{out}/ref-{k}-result.bin')
a, c = (np.where(np.stack(L), np.stack(R[k][0]), -1e9).argmax(1) for k in ('5m', '23m')); print(len(T), 'positions; 5M and 23M pick the same first move in %.0f%%' % (100 * (a == c).mean()))
