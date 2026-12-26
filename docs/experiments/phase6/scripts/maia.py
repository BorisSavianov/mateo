# Own, minimal version of the Maia-3 network for a throwaway test: reads the published weights, nothing else.
import math, chess, torch, torch.nn as nn, torch.nn.functional as F
class RMS(nn.Module):
    def __init__(s, w): super().__init__(); s.w = nn.Parameter(w.clone())
    def forward(s, x): return x * torch.rsqrt((x * x).mean(-1, keepdim=True) + 1.1920929e-07) * s.w
def lin(sd, k):
    w = sd[k + '.weight']; l = nn.Linear(w.shape[1], w.shape[0], bias=(k + '.bias') in sd); l.weight.data = w.clone()
    if (k + '.bias') in sd: l.bias.data = sd[k + '.bias'].clone()
    return l
def norm(sd, k): w = sd[k + '.weight']; l = nn.LayerNorm(w.shape[0]); l.weight.data = w.clone(); l.bias.data = sd[k + '.bias'].clone(); return l
class Block(nn.Module):
    def __init__(s, sd, i, heads):
        super().__init__(); p = f'transformer.layers.{i}.'; a = p + 'self_attn.'; s.h = heads; q = sd[a + 'mha.in_proj_weight']; s.d = q.shape[1]
        s.qkv = nn.Linear(s.d, 3 * s.d, bias=False); s.qkv.weight.data = q.clone(); s.out = lin(sd, a + 'mha.out_proj')
        s.sm1 = lin(sd, a + 'sm1') if a + 'sm1.weight' in sd else None
        s.sm2, s.sm3, s.ln1, s.ln2 = lin(sd, a + 'sm2'), lin(sd, a + 'sm3'), norm(sd, a + 'ln1'), norm(sd, a + 'ln2')
        s.l1, s.l2, s.n1, s.n2 = lin(sd, p + 'linear1'), lin(sd, p + 'linear2'), RMS(sd[p + 'norm1.weight']), RMS(sd[p + 'norm2.weight']); s.g = sd['smolgen_shared_weight'].shape[1]
    def forward(s, x, shared):
        y = s.sm1(x).reshape(-1, 64 * s.sm1.out_features) if s.sm1 is not None else x.mean(1)
        y = s.ln2(F.gelu(s.sm3(s.ln1(F.gelu(s.sm2(y)))))).view(-1, s.h, s.g)
        bias = torch.matmul(y, shared).view(-1, s.h, 64, 64)
        q, k, v = s.qkv(x).view(-1, 64, 3, s.h, s.d // s.h).permute(2, 0, 3, 1, 4).unbind(0)
        a = torch.softmax(torch.matmul(q, k.transpose(-1, -2)) / math.sqrt(s.d // s.h) + bias, -1)
        x = s.n1(x + s.out(torch.matmul(a, v).transpose(1, 2).reshape(-1, 64, s.d)))
        return s.n2(x + s.l2(F.gelu(s.l1(x))))
class Maia(nn.Module):
    def __init__(s, path):
        super().__init__(); sd = torch.load(path, map_location='cpu', weights_only=True); d = sd['token_projection.weight'].shape[0]; heads = {256: 8, 512: 16, 1024: 32}[d]
        s.lo, s.hi = nn.Parameter(sd['elo_embedding_low.weight'].clone()), nn.Parameter(sd['elo_embedding_high.weight'].clone())
        s.proj = lin(sd, 'token_projection'); s.shared = nn.Parameter(sd['smolgen_shared_weight'].t().contiguous())
        s.blocks = nn.ModuleList(Block(sd, i, heads) for i in range(8)); s.norm, s.last = norm(sd, 'transformer.norm'), norm(sd, 'last_ln')
        s.vh, s.v, s.ph, s.p = lin(sd, 'fc_value_hid'), lin(sd, 'fc_value'), lin(sd, 'fc_ponder_hid'), lin(sd, 'fc_ponder')
        s.f, s.t, s.promo = lin(sd, 'proj_sq_from'), lin(sd, 'proj_sq_to'), lin(sd, 'promo_bias_proj'); s.d = d
        assert set(k for k in sd if 'layers' not in k) == {'smolgen_shared_weight','elo_embedding_low.weight','elo_embedding_high.weight','token_projection.weight','token_projection.bias','transformer.norm.weight','transformer.norm.bias','last_ln.weight','last_ln.bias','fc_value_hid.weight','fc_value_hid.bias','fc_value.weight','fc_value.bias','fc_ponder_hid.weight','fc_ponder_hid.bias','fc_ponder.weight','fc_ponder.bias','proj_sq_from.weight','proj_sq_to.weight','promo_bias_proj.weight'}
    def elo(s, e): w = (e.clamp(0, 5000) / 5000).unsqueeze(-1); return (w * s.lo + (1 - w) * s.hi).unsqueeze(1).expand(-1, 64, -1)
    def forward(s, tokens, me, opp):            # (B,64,96), (B,), (B,)
        x = s.proj(torch.cat([tokens, s.elo(me), s.elo(opp)], -1))
        for b in s.blocks: x = b(x, s.shared)
        x = s.norm(x); f, t = s.f(x), s.t(x); base = torch.matmul(f, t.transpose(1, 2)) / math.sqrt(s.d)
        pb = s.promo(t[:, 56:64]) * math.sqrt(s.d)                      # (B,8 to,4)
        promo = (base[:, 48:56, 56:64].unsqueeze(-1) + pb.unsqueeze(1)).reshape(-1, 256)
        z = s.last(x.mean(1))
        return torch.cat([base.reshape(-1, 4096), promo], 1), s.v(F.relu(s.vh(z))), s.p(F.relu(s.ph(z)))
def planes(board):
    b = board if board.turn else board.mirror(); t = torch.zeros(64, 12)
    for sq, pc in b.piece_map().items(): t[sq, pc.piece_type - 1 + (0 if pc.color else 6)] = 1
    return t
def tokens(board, history=True):
    b = board.copy(); hs = [planes(b)]
    while history and b.move_stack and len(hs) < 8: b.pop(); hs.append(planes(b))
    hs.reverse(); hs = [hs[0]] * (8 - len(hs)) + hs
    return torch.cat(hs, 1).unsqueeze(0)
def index(board, m):
    f, t = (m.from_square, m.to_square) if board.turn else (chess.square_mirror(m.from_square), chess.square_mirror(m.to_square))
    if m.promotion: return 4096 + (f % 8) * 32 + (t % 8) * 4 + {5: 0, 4: 1, 3: 2, 2: 3}[m.promotion]
    return f * 64 + t
