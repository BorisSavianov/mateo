"""Makes the test values for Maia-3 with the original weights in PyTorch, not with the converted model.

    python Scripts/maia/fixtures.py <weights.pt> <output folder>

answers.json: games that end at a position, both ratings, and the chance of every legal move there.
"""
import json
import pathlib
import random
import sys

import chess
import torch

from network import Maia, index, tokens

torch.set_grad_enabled(False)
random.seed(3)
model = Maia(sys.argv[1]).eval()
STARTS = [chess.STARTING_FEN] * 6 + [
    "4k3/P6P/8/8/8/8/p6p/4K3 w - - 0 1",  # promotions, for both sides
    "r3k2r/pppqbppp/2npbn2/4p3/4P3/2NPBN2/PPPQBPPP/R3K2R b KQkq - 4 8",  # Black begins, castling
    "rnbqkbnr/ppp1p1pp/8/3pPp2/8/8/PPPP1PPP/RNBQKBNR w KQkq f6 0 3",  # en passant
]


def chances(board, player, opponent):
    moves = list(board.legal_moves)
    scores, _ = model(tokens(board), torch.tensor([float(player)]), torch.tensor([float(opponent)]))
    return dict(zip((m.uci() for m in moves), torch.softmax(scores[0][[index(board, m) for m in moves]].double(), 0).tolist()))


answers = []
while len(answers) < 150:
    start = random.choice(STARTS)
    board, ratings = chess.Board(start), [random.randrange(600, 2250, 50) for _ in range(2)]
    if board.turn == chess.WHITE:
        ratings.reverse()
    while not board.is_game_over(claim_draw=False) and len(board.move_stack) < 120 and len(answers) < 150:
        share = chances(board, ratings[board.turn], ratings[not board.turn])
        promotes = any(len(move) == 5 for move in share)
        if random.random() < (0.5 if promotes else 0.1):
            answers.append({
                "start": start, "moves": " ".join(m.uci() for m in board.move_stack),
                "ratings": [ratings[board.turn], ratings[not board.turn]],
                "chances": {move: round(value, 6) for move, value in share.items()},
            })
        board.push_uci(random.choices(list(share), share.values())[0])
folder = pathlib.Path(sys.argv[2])
(folder / "answers.json").write_text(json.dumps(answers, separators=(",", ":")))
print(len(answers), "positions,", sum(a["start"] != chess.STARTING_FEN for a in answers), "from other starts,",
      sum(any(len(m) == 5 for m in a["chances"]) for a in answers), "with promotions")
