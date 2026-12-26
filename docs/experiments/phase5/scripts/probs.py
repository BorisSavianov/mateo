# Maia-3 (23M) on the same real games: how likely a player at each side's level is to play each move. Ratings are Lichess rapid, moved to the blitz scale Maia-3 was trained on.
import sys, json; sys.path.insert(0, sys.argv[1]); import torch, chess, maia, time
torch.set_grad_enabled(False); G = json.load(open(sys.argv[3])); m = maia.Maia(sys.argv[2]).eval().to('mps'); t0 = time.time()
P = [(1000, 860), (1280, 1080), (1430, 1230), (1580, 1380), (1790, 1620), (2015, 1880)]            # rapid -> blitz, from ChessGoals' table
def blitz(r):
    for (a, x), (b, y) in zip(P, P[1:]):
        if r <= b: return x + (r - a) * (y - x) / (b - a)
    return P[-1][1]
J = []
for gi, g in enumerate(G):
    b = chess.Board(); h = [maia.planes(b)]; g['p'], g['v'] = [], []
    for i, u in enumerate(g['u']):
        me, op = (g['w'], g['b']) if b.turn else (g['b'], g['w']); J.append((gi, i, torch.cat([h[0]] * (8 - len(h)) + h, 1), blitz(me), blitz(op), b.fen(), [(x.uci(), maia.index(b, x)) for x in b.legal_moves])); b.push_uci(u); h = (h + [maia.planes(b)])[-8:]
for k in range(0, len(J), 256):
    B = J[k:k + 256]; p, v, _ = m(torch.stack([x[2] for x in B]).to('mps'), torch.tensor([x[3] for x in B]).to('mps').float(), torch.tensor([x[4] for x in B]).to('mps').float()); p, v = p.float().cpu(), torch.softmax(v.float(), -1).cpu()
    for x, l, w in zip(B, p, v):
        q = torch.softmax(l[[i for _, i in x[6]]], 0); G[x[0]]['p'].append({u: round(float(y), 5) for (u, _), y in zip(x[6], q)}); G[x[0]]['v'].append([round(float(z), 4) for z in w])
json.dump(G, open(sys.argv[3], 'w')); print(len(J), 'positions', f'{time.time()-t0:.0f} s')
s = n = 0
for g in G:
    for u, p in zip(g['u'], g['p']): n += 1; s += max(p, key=p.get) == u
print(f'Maia-3 first choice = move played: {100*s/n:.1f}%')
