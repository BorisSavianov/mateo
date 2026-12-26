#!/usr/bin/env python3
"""Writes Modules/Tests/ChessCoreTests/Fixtures/positions.json with python-chess (tested with 2.0.0),
so the rules are checked against an implementation that was written separately.

usage: make-fixtures.py <out.json> [lines.json with real games]
"""
import json
import random
import sys

import chess

rng = random.Random(20261226)
seen, out = set(), []


def add(board):
    fen = board.fen()
    if fen in seen:
        return
    seen.add(fen)
    moves = sorted(f"{m.uci()} {board.san(m)}" for m in board.legal_moves)
    out.append({
        "fen": fen,
        "moves": moves,
        "check": board.is_check(),
        "dead": board.is_insufficient_material(),
        "canWin": [not board.has_insufficient_material(c) for c in (chess.WHITE, chess.BLACK)],
    })


def sample(count, make):
    target = len(out) + count
    while len(out) < target:
        board = make()
        if board is not None:
            add(board)


def random_game():
    """A position from a random game, leaning toward captures, promotions and castling."""
    board = chess.Board()
    for _ in range(rng.randint(1, 160)):
        moves = list(board.legal_moves)
        if not moves:
            break
        special = [m for m in moves if m.promotion or board.is_capture(m) or board.is_castling(m)]
        board.push(rng.choice(special if special and rng.random() < 0.4 else moves))
    return board


def sparse(kinds, most):
    """A random legal position with two kings and a few pieces."""
    def make():
        board = chess.Board(None)
        squares = rng.sample(range(64), 2 + rng.randint(0, most))
        board.set_piece_at(squares[0], chess.Piece(chess.KING, chess.WHITE))
        board.set_piece_at(squares[1], chess.Piece(chess.KING, chess.BLACK))
        for square in squares[2:]:
            kind = rng.choice(kinds)
            if kind == chess.PAWN and chess.square_rank(square) in (0, 7):
                return None
            board.set_piece_at(square, chess.Piece(kind, rng.choice([chess.WHITE, chess.BLACK])))
        board.turn = rng.choice([chess.WHITE, chess.BLACK])
        return board if board.is_valid() else None
    return make


sample(900, random_game)
sample(300, sparse([chess.KNIGHT, chess.BISHOP], 3))
sample(300, sparse([chess.PAWN, chess.KNIGHT, chess.BISHOP, chess.ROOK, chess.QUEEN], 6))
if len(sys.argv) > 2:
    games = json.load(open(sys.argv[2]))
    fens = [fen for game in games for fen in game["f"]]
    for fen in rng.sample(fens, 500):
        add(chess.Board(fen))
json.dump(out, open(sys.argv[1], "w"), separators=(",", ":"))
print(len(out), "positions,", sum(len(p["moves"]) for p in out), "moves,", sum(p["dead"] for p in out), "dead by material")


def judged(board):
    """How Mateo ends a game (draws count without being claimed), in the order it checks."""
    if board.is_checkmate():
        return "checkmate"
    if board.is_stalemate():
        return "stalemate"
    if board.is_insufficient_material():
        return "material"
    if board.is_repetition(3):
        return "repetition"
    if board.halfmove_clock >= 100:
        return "fifty"
    return None


def game(start):
    """A game in which both sides often step back, so that repetitions happen."""
    board = chess.Board(start)
    moves, end = [], None
    while end is None and len(moves) < 600:
        legal = list(board.legal_moves)
        back = None
        if len(board.move_stack) >= 2:
            last = board.move_stack[-2]
            back = chess.Move(last.to_square, last.from_square)
        quiet = [m for m in legal if not board.is_capture(m) and board.piece_type_at(m.from_square) != chess.PAWN]
        if back in legal and rng.random() < back_rate:
            move = back
        elif quiet and rng.random() < quiet_rate:
            move = rng.choice(quiet)
        else:
            move = rng.choice(legal)
        board.push(move)
        moves.append(move.uci())
        end = judged(board)
    return {"start": start, "moves": " ".join(moves), "end": end, "mate": board.turn == chess.BLACK}


games = []
starts = [chess.STARTING_FEN, "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", "4k3/2p1p1p1/8/1P1P1P2/8/8/8/4K3 b - - 0 1",
          "6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 90 60"]
for number in range(600):
    back_rate, quiet_rate = [(0.6, 0.9), (0.2, 0.95), (0.0, 0.99), (0.5, 0.5)][number // 4 % 4]
    games.append(game(starts[number % 4]))
json.dump(games, open(sys.argv[1].replace("positions", "games"), "w"), separators=(",", ":"))
print(len(games), "games:", {end: sum(g["end"] == end for g in games) for end in sorted({str(g["end"]) for g in games} - {"None"})})
