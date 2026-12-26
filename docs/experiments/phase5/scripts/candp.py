# Maia-3's chance of each candidate move, for a player of that level, with the real game history
import sys, json, pickle; sys.path.insert(0, sys.argv[1]); import torch, chess, maia
torch.set_grad_enabled(False); S = json.load(open(sys.argv[3])); G = {g['id']: g for g in pickle.load(open(sys.argv[4], 'rb')) if g['k'] == 'R' and g['e']}; m = maia.Maia(sys.argv[2]).eval().to('mps'); P = [(1000, 860), (1280, 1080), (1430, 1230), (1580, 1380), (1790, 1620), (2015, 1880)]
def blitz(r):
    for (a, x), (b, y) in zip(P, P[1:]):
        if r <= b: return x + (r - a) * (y - x) / (b - a)
    return P[-1][1]
J = []
for r in S:
    b = chess.Board(); h = [maia.planes(b)]
    for s in G[r['id']]['s'][:r['i']]: b.push_san(s); h = (h + [maia.planes(b)])[-8:]
    assert b.fen() == r['f']; J.append((torch.cat([h[0]] * (8 - len(h)) + h, 1), blitz(r['me']), blitz(r['op']), [(x.uci(), maia.index(b, x)) for x in b.legal_moves]))
for k in range(0, len(J), 256):
    B = J[k:k + 256]; p, v, _ = m(torch.stack([x[0] for x in B]).to('mps'), torch.tensor([x[1] for x in B]).to('mps').float(), torch.tensor([x[2] for x in B]).to('mps').float()); p = p.float().cpu()
    for r, x, l in zip(S[k:k + 256], B, p): q = torch.softmax(l[[i for _, i in x[3]]], 0).tolist(); d = {u: y for (u, _), y in zip(x[3], q)}; r['p'] = d[r['u']]; r['ptop'] = max(q)
json.dump(S, open(sys.argv[3], 'w')); print(len(S), 'done')
