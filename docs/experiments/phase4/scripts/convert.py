import sys, warnings; sys.path.insert(0, sys.argv[1]); warnings.filterwarnings('ignore')
import torch, numpy as np, coremltools as ct, maia, time
src, out, tag, prec = sys.argv[2:6]
m = maia.Maia(src).eval(); ex = (torch.rand(1, 64, 96), torch.tensor([1100.]), torch.tensor([1200.]))
with torch.no_grad(): ep = torch.export.export(m, ex).run_decompositions({})
t = time.time(); f = np.float16 if prec == 'fp16' else np.float32
ml = ct.convert(ep, convert_to='mlprogram', minimum_deployment_target=ct.target.iOS18, compute_precision=ct.precision.FLOAT16 if prec == 'fp16' else ct.precision.FLOAT32,
    inputs=[ct.TensorType('board', (1, 64, 96), dtype=f), ct.TensorType('player', (1,), dtype=np.float32), ct.TensorType('opponent', (1,), dtype=np.float32)],
    outputs=[ct.TensorType('moves', dtype=np.float32), ct.TensorType('result', dtype=np.float32), ct.TensorType('ponder', dtype=np.float32)])
ml.save(f'{out}/maia3-{tag}-{prec}.mlpackage'); print(tag, prec, 'converted in %.0f s' % (time.time() - t))
