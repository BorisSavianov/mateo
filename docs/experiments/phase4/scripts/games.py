# Eight human-like games at varied ratings, as input for the review tests.
import sys; sys.path.insert(0, sys.argv[1]); import torch, chess, maia, random, json
torch.set_grad_enabled(False); torch.manual_seed(11); random.seed(11); m = maia.Maia(f'{sys.argv[2]}/maia3-23m.pt').eval(); out = []
for e in (800, 900, 1000, 1100, 1200, 1400, 1600, 1800):
    b = chess.Board(); E = torch.tensor([float(e)]); fens, ucis, probs = [b.fen()], [], []
    while not b.is_game_over(claim_draw=True) and len(b.move_stack) < 80:
        p, _, _ = m(maia.tokens(b), E, E); mv = list(b.legal_moves); q = torch.softmax(p[0][torch.tensor([maia.index(b, x) for x in mv])], 0); k = int(torch.multinomial(q, 1)); probs.append({x.uci(): round(float(y), 4) for x, y in zip(mv, q)}); ucis.append(mv[k].uci()); b.push(mv[k]); fens.append(b.fen())
    out.append(dict(rating=e, fens=fens, moves=ucis, probs=probs, result=b.result(claim_draw=True)))
json.dump(out, open(sys.argv[3], 'w')); print([(g['rating'], len(g['moves']), g['result']) for g in out], sum(len(g['fens']) for g in out), 'positions')
