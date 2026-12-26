import sys; sys.path.insert(0, sys.argv[1]); import torch, chess, maia
torch.set_grad_enabled(False)
lines = {'start': '', 'after 1 e4 (black)': 'e4', 'italian, white move 4': 'e4 e5 Nf3 Nc6 Bc4 Bc5', "scholar's mate threat (black)": 'e4 e5 Bc4 Nc6 Qh5', 'mate in 1 there (white)': 'e4 e5 Bc4 Nc6 Qh5 Nf6', 'hanging queen (black)': 'e4 e5 Nf3 Nc6 d4 exd4 Qxd4'}
for f in sys.argv[2:]:
    m = maia.Maia(f).eval(); print(f.split('/')[-1])
    for name, l in lines.items():
        b = chess.Board(); [b.push_san(x) for x in l.split()]
        for elo in (700, 1100, 1900):
            e = torch.tensor([float(elo)]); p, v, _ = m(maia.tokens(b), e, e); q = torch.softmax(p[0], 0); idx = {mv: maia.index(b, mv) for mv in b.legal_moves}
            legal = sum(q[i].item() for i in idx.values()); top = sorted(((q[i].item() / legal, b.san(mv)) for mv, i in idx.items()), reverse=True)[:4]; w = torch.softmax(v[0], 0)
            print(f'  {name:30s} {elo:5d} legal {legal:.4f}  ' + ', '.join(f'{s} {100*x:.0f}%' for x, s in top) + f'   loss/draw/win {w[0]:.2f}/{w[1]:.2f}/{w[2]:.2f}')
