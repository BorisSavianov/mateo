#!/usr/bin/env python3
"""What python-chess reads from a PGN file, one JSON line per game, for PGNReferenceTests.
Tested with python-chess 2.0.0.

usage: pgn-reference.py random <out.pgn> <out.jsonl>   writes a file of random games, then reads it
       pgn-reference.py read <in.pgn> <out.jsonl>      reads a file of your own
"""
import hashlib
import json
import random
import re
import sys

import chess
import chess.pgn

COMMAND = re.compile(r"\[%(clk|eval)\s[^\]]*\]")


def words(comments):
    return " ".join(COMMAND.sub(" ", " ".join(comments)).split())


def node(child):
    score = child.eval()
    if score is not None:
        white = score.white()
        score = {"mate": white.mate()} if white.is_mate() else {"cp": white.score()}
    clock = child.clock()
    return {
        "m": child.move.uci(),
        "n": sorted(child.nags),
        "c": words(child.comments),
        "s": words(child.starting_comments),
        "k": None if clock is None else round(clock * 1000),
        "e": score,
    }


def line(first):
    """A line of play from its first move, each move with the lines that replace it."""
    out = []
    child = first
    while child is not None:
        entry = node(child)
        # Alternatives to a move hang on the move before it; only its first child carries them on.
        entry["v"] = [line(other) for other in child.parent.variations[1:]] if child is child.parent.variations[0] else []
        out.append(entry)
        child = child.variations[0] if child.variations else None
    return out


def ending(board):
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


def record_id(headers):
    site = re.match(r"https?://lichess\.org/([A-Za-z0-9]{8})", headers.get("Site", ""))
    return hashlib.sha256(f"lichess.org/{site[1]}".encode()).hexdigest()[:32] if site else None


def known(value):
    return None if value in ("", "?") else value


def begun(headers):
    date, time = headers.get("UTCDate"), headers.get("UTCTime")
    return f"{date.replace('.', '-')}T{time}+00:00" if date and time else None


def reference(game):
    h = game.headers
    return {
        "errors": len(game.errors),
        "white": known(h.get("White", "")),
        "black": known(h.get("Black", "")),
        "result": h.get("Result", "*"),
        "id": record_id(h),
        "begun": begun(h),
        "comment": words(game.comments),
        "end": ending(game.end().board()),
        "line": line(game.variations[0]) if game.variations else [],
    }


def read(path, out):
    with open(path, encoding="utf-8-sig") as pgn, open(out, "w", encoding="utf-8") as jsonl:
        while game := chess.pgn.read_game(pgn):
            jsonl.write(json.dumps(reference(game), ensure_ascii=False) + "\n")


def grow(rng, at, length, depth):
    """Random moves from the node `at`, with comments, marks, clocks, scores and variations."""
    for _ in range(length):
        board = at.board()
        moves = list(board.legal_moves)
        if not moves or board.is_insufficient_material():
            return
        move = rng.choice(moves)
        child = at.add_variation(move)
        if rng.random() < 0.08:
            child.nags.add(rng.randint(1, 19))
        if rng.random() < 0.08:
            child.comments = [rng.choice(["good", "bad?", "Ünïcode ♞", "two\nlines", "[%cal Ge2e4]", "1-0 ( )"])]
        if rng.random() < 0.7:
            child.set_clock(rng.randrange(0, 60000) / 10)
        if rng.random() < 0.15:
            score = chess.engine.Mate(rng.choice([-3, -1, 2, 7])) if rng.random() < 0.1 else chess.engine.Cp(rng.randint(-999, 999))
            child.set_eval(chess.engine.PovScore(score, chess.WHITE))
        if depth and rng.random() < 0.06 and len(moves) > 1:
            other = at.add_variation(rng.choice([m for m in moves if m != move]))
            if rng.random() < 0.3:
                other.starting_comments = ["instead"]
            grow(rng, other, rng.randint(0, 5), depth - 1)
        at = child


def random_games(out):
    import chess.engine  # noqa: F401, for the scores

    rng = random.Random(20261226)
    with open(out, "w", encoding="utf-8") as pgn:
        for number in range(150):
            game = chess.pgn.Game()
            if number % 5 == 0:
                board = chess.Board()
                for _ in range(rng.randint(10, 40)):
                    if not board.is_game_over():
                        board.push(rng.choice(list(board.legal_moves)))
                if board.is_game_over():
                    board.pop()
                board.move_stack.clear()
                game.setup(board)
            game.headers.update({"White": f"Player{number}", "Black": "Other", "Date": "2026.11.01"})
            grow(rng, game, rng.randint(1, 80), 3)
            board = game.end().board()
            outcome = board.outcome(claim_draw=True)
            game.headers["Result"] = outcome.result() if outcome else rng.choice(["1-0", "0-1", "1/2-1/2", "*"])
            print(game, file=pgn, end="\n\n")


if __name__ == "__main__":
    if len(sys.argv) == 4 and sys.argv[1] == "random":
        import chess.engine

        random_games(sys.argv[2])
        read(sys.argv[2], sys.argv[3])
    elif len(sys.argv) == 4 and sys.argv[1] == "read":
        read(sys.argv[2], sys.argv[3])
    else:
        sys.exit(__doc__)
