# Compare my rebuild (and the converted Core ML model) with answers recorded from the original Maia-3 code
import sys, json, subprocess; sys.path.insert(0, sys.argv[1]); import torch, chess, maia, numpy as np
torch.set_grad_enabled(False); size = sys.argv[3]; m = maia.Maia(f'{sys.argv[2]}/maia3-{size}.pt').eval(); ml = None
if len(sys.argv) > 4:
    import coremltools as ct; ml = ct.models.MLModel(sys.argv[4], compute_units=ct.ComputeUnit.CPU_AND_NE)
d = json.loads(subprocess.run(['curl', '-s', '-m', '40', '-A', 'curl/8', f'https://raw.githubusercontent.com/fianchettolab/emula/HEAD/Tools/maia3_export/fixtures/maia3-{size}-fixtures.json'], capture_output=True, text=True).stdout)
C = d['cases']; res = {}
def stats(name, probs, wdl):
    top = tie = 0; w = []; shift = []; wd = []
    for c, p, z in zip(C, probs, wdl):
        b = chess.Board(c['start_fen']); [b.push_uci(x) for x in c['moves']]; ls = list(b.legal_moves); q = {x.uci(): float(p[maia.index(b, x)]) for x in ls}
        s = torch.softmax(torch.tensor(list(q.values()), dtype=torch.float64), 0); q = dict(zip(q, s.tolist())); best = max(q, key=q.get)
        ref = {t['uci']: t['prob'] for t in c['top_moves']}; top += best == c['top_moves'][0]['uci']; tie += c['near_tie']; e = max(abs(q[u] - v) for u, v in ref.items()); w.append(e); shift.append(sum(abs(q[u] - v) for u, v in ref.items()) / 2)
        if z is not None: v = torch.softmax(torch.tensor(z, dtype=torch.float64), 0); wd.append(max(abs(float(v[0]) - c['value']['loss']), abs(float(v[2]) - c['value']['win'])))
    print(f'{size} {name}: {len(C)} cases, same first choice {top}, biggest difference in any chance {100*max(w):.3f} points, average shift {100*sum(shift)/len(shift):.4f} points, biggest difference in win or loss chance {100*max(wd):.3f} points' if wd else f'{size} {name}: {len(C)} cases, same first choice {top}, biggest {100*max(w):.3f}, average {100*sum(shift)/len(shift):.4f}')
tok = []
for c in C: b = chess.Board(c['start_fen']); [b.push_uci(x) for x in c['moves']]; tok.append(maia.tokens(b, history=c['history_mode'] == 'history'))
tok = torch.cat(tok); me = torch.tensor([float(c['self_elo']) for c in C]); op = torch.tensor([float(c['opponent_elo']) for c in C]); P = []; V = []
for i in range(0, len(C), 32): p, v, _ = m(tok[i:i + 32], me[i:i + 32], op[i:i + 32]); P += list(p); V += v.tolist()
print('made with', d['meta']['model'], 'original code at', d['meta']['maia3_commit'][:10], 'PyTorch', d['meta']['torch']); stats('my rebuild', P, V)
if ml:
    names = [i.name for i in ml.get_spec().description.input]; P = []; V = []
    for i in range(len(C)):
        o = ml.predict({names[0]: tok[i:i + 1].numpy().astype(np.float32), names[1]: me[i:i + 1].numpy().astype(np.float32), names[2]: op[i:i + 1].numpy().astype(np.float32)}); a = sorted(o.values(), key=lambda x: -np.asarray(x).size); P.append(torch.tensor(np.asarray(a[0]).reshape(-1))); V.append(np.asarray(a[1]).reshape(-1).tolist() if np.asarray(a[1]).size == 3 else None)
    stats('Core ML half precision', P, V)
