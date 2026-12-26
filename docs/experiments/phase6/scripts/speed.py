import sys; sys.path.insert(0, sys.argv[1]); import torch, maia, time
torch.set_grad_enabled(False)
for z in ('23m', '79m'):
    for half in (False, True):
        m = maia.Maia(f'{sys.argv[2]}/maia3-{z}.pt').eval().to('mps'); m = m.half() if half else m
        for n in (128, 256, 512):
            x = torch.rand(n, 64, 96, device='mps'); e = torch.full((n,), 1000., device='mps'); x = x.half() if half else x; e = e.half() if half else e
            for _ in range(3): m(x, e, e)[0].sum().item()
            t = time.time(); k = 8
            for _ in range(k): m(x, e, e)[0].sum().item()
            print(z, 'half' if half else 'full', n, f'{(time.time()-t)/k*1000:.0f} ms a batch, {n*k/(time.time()-t):.0f} positions a second', flush=True)
