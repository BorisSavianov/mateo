# Does half precision on the graphics chip give the larger model's own answers? And does it predict people's moves as well as published?
import sys; sys.path.insert(0, sys.argv[1]); import torch, chess, maia, pickle, random
torch.set_grad_enabled(False); G = pickle.load(open(sys.argv[3], 'rb')); print(type(G), len(G)); g = G[0] if isinstance(G, list) else list(G.items())[0]; print(str(g)[:400])
