"""Maia-3's network (University of Toronto, AGPL v3), written so that Core ML can convert it.

It reads the published weights and gives the same answers as the original. Used by convert.py and fixtures.py only:
the app contains no Python.
"""
import math

import chess
import torch
import torch.nn as nn
import torch.nn.functional as F


def linear(weights, key):
    weight, bias = weights[f"{key}.weight"], weights.get(f"{key}.bias")
    layer = nn.Linear(weight.shape[1], weight.shape[0], bias=bias is not None)
    layer.weight.data = weight.clone()
    if bias is not None:
        layer.bias.data = bias.clone()
    return layer


def layer_norm(weights, key):
    layer = nn.LayerNorm(weights[f"{key}.weight"].shape[0])
    layer.weight.data, layer.bias.data = weights[f"{key}.weight"].clone(), weights[f"{key}.bias"].clone()
    return layer


class RMSNorm(nn.Module):
    def __init__(self, weight):
        super().__init__()
        self.weight = nn.Parameter(weight.clone())

    def forward(self, x):
        return x * torch.rsqrt((x * x).mean(-1, keepdim=True) + 1.1920929e-07) * self.weight


class Block(nn.Module):
    def __init__(self, weights, number, heads):
        super().__init__()
        layer = f"transformer.layers.{number}."
        attention = layer + "self_attn."
        self.heads, self.inner = heads, weights["smolgen_shared_weight"].shape[1]
        joined = weights[attention + "mha.in_proj_weight"]
        self.width = joined.shape[1]
        self.qkv = nn.Linear(self.width, 3 * self.width, bias=False)
        self.qkv.weight.data = joined.clone()
        self.out = linear(weights, attention + "mha.out_proj")
        self.squeeze = linear(weights, attention + "sm1") if attention + "sm1.weight" in weights else None
        self.bias1, self.bias2 = linear(weights, attention + "sm2"), linear(weights, attention + "sm3")
        self.bias_norm1, self.bias_norm2 = layer_norm(weights, attention + "ln1"), layer_norm(weights, attention + "ln2")
        self.linear1, self.linear2 = linear(weights, layer + "linear1"), linear(weights, layer + "linear2")
        self.norm1, self.norm2 = RMSNorm(weights[layer + "norm1.weight"]), RMSNorm(weights[layer + "norm2.weight"])

    def forward(self, x, shared):
        y = x.mean(1) if self.squeeze is None else self.squeeze(x).reshape(-1, 64 * self.squeeze.out_features)
        y = self.bias_norm2(F.gelu(self.bias2(self.bias_norm1(F.gelu(self.bias1(y))))))
        bias = torch.matmul(y.view(-1, self.heads, self.inner), shared).view(-1, self.heads, 64, 64)
        size = self.width // self.heads
        q, k, v = self.qkv(x).view(-1, 64, 3, self.heads, size).permute(2, 0, 3, 1, 4).unbind(0)
        attention = torch.softmax(torch.matmul(q, k.transpose(-1, -2)) / math.sqrt(size) + bias, -1)
        x = self.norm1(x + self.out(torch.matmul(attention, v).transpose(1, 2).reshape(-1, 64, self.width)))
        return self.norm2(x + self.linear2(F.gelu(self.linear1(x))))


class Maia(nn.Module):
    """Input: 64 squares with 96 numbers each, and both ratings. Output: a score for each move, and for the result."""

    def __init__(self, path):
        super().__init__()
        weights = torch.load(path, map_location="cpu", weights_only=True)
        self.width = weights["token_projection.weight"].shape[0]
        self.low = nn.Parameter(weights["elo_embedding_low.weight"].clone())
        self.high = nn.Parameter(weights["elo_embedding_high.weight"].clone())
        self.project = linear(weights, "token_projection")
        self.shared = nn.Parameter(weights["smolgen_shared_weight"].t().contiguous())
        self.blocks = nn.ModuleList(Block(weights, i, self.width // 32) for i in range(8))
        self.norm, self.last = layer_norm(weights, "transformer.norm"), layer_norm(weights, "last_ln")
        self.value1, self.value2 = linear(weights, "fc_value_hid"), linear(weights, "fc_value")
        self.source, self.target = linear(weights, "proj_sq_from"), linear(weights, "proj_sq_to")
        self.promotion = linear(weights, "promo_bias_proj")

    def rating(self, value):
        share = (value.clamp(0, 5000) / 5000).unsqueeze(-1)
        return (share * self.low + (1 - share) * self.high).unsqueeze(1).expand(-1, 64, -1)

    def forward(self, board, player, opponent):
        x = self.project(torch.cat([board, self.rating(player), self.rating(opponent)], -1))
        for block in self.blocks:
            x = block(x, self.shared)
        x = self.norm(x)
        source, target = self.source(x), self.target(x)
        moves = torch.matmul(source, target.transpose(1, 2)) / math.sqrt(self.width)
        extra = self.promotion(target[:, 56:64]) * math.sqrt(self.width)
        promotions = (moves[:, 48:56, 56:64].unsqueeze(-1) + extra.unsqueeze(1)).reshape(-1, 256)
        result = self.value2(F.relu(self.value1(self.last(x.mean(1)))))
        return torch.cat([moves.reshape(-1, 4096), promotions], 1), result


def planes(board):
    """Twelve numbers for each square, seen by the side to move: its own pieces first."""
    seen, out = board if board.turn else board.mirror(), torch.zeros(64, 12)
    for square, piece in seen.piece_map().items():
        out[square, piece.piece_type - 1 + (0 if piece.color else 6)] = 1
    return out


def tokens(board):
    """The last eight positions, oldest first. With fewer, the oldest is repeated."""
    board, history = board.copy(), []
    while len(history) < 8:
        history.insert(0, planes(board))
        if not board.move_stack:
            break
        board.pop()
    return torch.cat([history[0]] * (8 - len(history)) + history, 1).unsqueeze(0)


def index(board, move):
    """Where a move's score is among the 4,352."""
    source, target = move.from_square, move.to_square
    if not board.turn:
        source, target = chess.square_mirror(source), chess.square_mirror(target)
    if move.promotion:
        return 4096 + source % 8 * 32 + target % 8 * 4 + (chess.QUEEN - move.promotion)
    return source * 64 + target
