import sys, torch
for f in sys.argv[1:]:
    c = torch.load(f, map_location='cpu', weights_only=True)
    s = c['model_state_dict'] if isinstance(c, dict) and 'model_state_dict' in c else c
    print(f.split('/')[-1], 'top keys', list(c.keys())[:6] if 'model_state_dict' in c else 'state dict only', 'tensors', len(s), 'parameters', sum(v.numel() for v in s.values()))
    for k, v in s.items():
        if 'layers.' in k and 'layers.0.' not in k: continue
        print('  ', k, tuple(v.shape), str(v.dtype).replace('torch.', ''))
