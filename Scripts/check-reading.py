"""Holds every claim the app's reading made against python-chess, from the position and the engine's lines alone.

Shares no code with the app: it works from the definitions in docs/superpowers/plans/2026-12-31-learn.md.

    Vendor/venv/bin/python -B Scripts/check-reading.py readings.json
"""
import json
import math
import sys

import chess

VALUE = {chess.PAWN: 1, chess.KNIGHT: 3, chess.BISHOP: 3, chess.ROOK: 5, chess.QUEEN: 9, chess.KING: 0}
OFFICERS = (chess.KNIGHT, chess.BISHOP, chess.ROOK, chess.QUEEN)
SPACE = 6
NAMES = {chess.KNIGHT: "knight", chess.BISHOP: "bishop", chess.ROOK: "rook", chess.QUEEN: "queen"}


def chance(score, white):
    if score.startswith("#"):
        value = 100.0 if int(score[1:]) > 0 else 0.0
    else:
        x = max(-1000, min(1000, int(score)))
        value = 50 + 50 * (2 / (1 + math.exp(-0.00368208 * x)) - 1)
    return value if white else 100 - value


def rank(square, side):
    r = chess.square_rank(square)
    return r if side else 7 - r


def of(board, side, *kinds):
    return [s for kind in kinds for s in board.pieces(kind, side)]


def taken_value(board, move):
    if board.is_en_passant(move):
        return 1
    piece = board.piece_at(move.to_square)
    return VALUE[piece.piece_type] if piece else 0


def gain(board, square):
    """The most the side to move wins by taking on a square, either side free to stop."""
    best = 0
    for move in list(board.legal_moves):
        if move.to_square != square or not board.is_capture(move):
            continue
        won = taken_value(board, move) + (VALUE[move.promotion] - 1 if move.promotion else 0)
        board.push(move)
        best = max(best, won - gain(board, square))
        board.pop()
    return best


def after(board, move):
    result = board.copy(stack=False)
    result.push(move)
    return result


def on_start(board, square):
    piece = board.piece_at(square)
    homes = {chess.KNIGHT: (1, 6), chess.BISHOP: (2, 5), chess.ROOK: (0, 7), chess.QUEEN: (3,)}
    return rank(square, piece.color) == 0 and chess.square_file(square) in homes.get(piece.piece_type, ())


def is_idle(board, square):
    piece = board.piece_at(square)
    if not piece or piece.color != board.turn or piece.piece_type not in OFFICERS:
        return False
    if on_start(board, square):
        return True
    return all(gain(after(board, m), m.to_square) > taken_value(board, m)
               for m in board.legal_moves if m.from_square == square)


def is_passed(board, square, side):
    return not any(abs(chess.square_file(p) - chess.square_file(square)) <= 1 and rank(p, side) > rank(square, side)
                   for p in board.pieces(chess.PAWN, not side))


def is_break(board, move):
    piece = board.piece_at(move.from_square)
    if piece.piece_type != chess.PAWN or board.is_capture(move) or move.promotion:
        return False
    then = after(board, move)
    hits = [s for s in then.attacks(move.to_square) if then.piece_at(s) == chess.Piece(chess.PAWN, not piece.color)]
    return bool(hits) and gain(then, move.to_square) == 0


def reach(board, side):
    seen = set()
    for square, piece in board.piece_map().items():
        if piece.color == side:
            seen.update(s for s in board.attacks(square) if rank(s, side) >= 4)
    return len(seen)


def is_bare(board, side):
    king = board.king(side)
    if rank(king, side) > 1:
        return False
    cover = [p for p in board.pieces(chess.PAWN, side)
             if abs(chess.square_file(p) - chess.square_file(king)) <= 1 and 0 <= rank(p, side) - rank(king, side) <= 2]
    beside = [s for s in chess.SQUARES if chess.square_distance(s, king) == 1]
    attackers = [p for p in of(board, not side, *OFFICERS) if any(s in board.attacks(p) for s in beside)]
    defenders = [p for p in of(board, side, *OFFICERS) if chess.square_distance(p, king) <= 2]
    return len(cover) < 2 and len(attackers) > len(defenders)


def is_endgame(board):
    return not board.queens and all(len(of(board, side, chess.KNIGHT, chess.BISHOP, chess.ROOK)) <= 2
                                    for side in chess.COLORS)


def fact_holds(board, fact):
    kind, side = fact["kind"], fact["side"] == "white"
    square = chess.parse_square(fact["square"])
    mine = board.turn
    pawns = board.pieces(chess.PAWN, side)
    file = chess.square_file(square)
    if kind not in ("bareKing", "passedPawn", "isolatedPawn", "doubledPawn") and side != mine:
        return False
    if kind == "idle":
        return is_idle(board, square)
    if kind in ("openFile", "halfOpenFile"):
        own = any(chess.square_file(p) == file for p in board.pieces(chess.PAWN, side))
        theirs = any(chess.square_file(p) == file for p in board.pieces(chess.PAWN, not side))
        return bool(of(board, side, chess.ROOK, chess.QUEEN)) and not own and theirs == (kind == "halfOpenFile")
    if kind == "passedPawn":
        return square in pawns and is_passed(board, square, side)
    if kind == "isolatedPawn":
        return square in pawns and not any(abs(chess.square_file(p) - file) == 1 for p in pawns)
    if kind == "doubledPawn":
        return square in pawns and any(chess.square_file(p) == file and rank(p, side) < rank(square, side) for p in pawns)
    if kind == "outpost":
        piece = board.piece_at(square)
        return (rank(square, side) >= 4 and (piece is None or piece.color == side)
                and any(a in pawns for a in board.attackers(side, square))
                and not any(abs(chess.square_file(p) - file) == 1 and rank(p, side) > rank(square, side)
                            for p in board.pieces(chess.PAWN, not side)))
    if kind == "pawnBreak":
        return any(m.to_square == square and is_break(board, m) for m in board.legal_moves)
    if kind == "space":
        forward = {s: sum(rank(p, s) >= 3 for p in board.pieces(chess.PAWN, s)) for s in chess.COLORS}
        return (square in pawns and reach(board, side) - reach(board, not side) >= SPACE
                and rank(square, side) == max(rank(p, side) for p in pawns) and forward[side] > forward[not side]
                and not any(rank(p, side) <= 3 for p in board.pieces(chess.PAWN, not side)))
    if kind == "bishopPair":
        return len(board.pieces(chess.BISHOP, side)) >= 2 and len(board.pieces(chess.BISHOP, not side)) < 2
    if kind == "bareKing":
        return square == board.king(side) and is_bare(board, side)
    if kind == "homeKing":
        return square == board.king(side) and rank(square, side) <= 1 and is_endgame(board)
    return False


def sentence_holds(board, fact):
    """The two sentences that say more than their kind does."""
    square = chess.parse_square(fact["square"])
    if fact["kind"] == "idle":
        if "starting square" in fact["sentence"]:
            return on_start(board, square)
        return not on_start(board, square)
    if fact["kind"] == "openFile":
        held = any(chess.square_file(r) == chess.square_file(square)
                   for r in board.pieces(chess.ROOK, fact["side"] == "white"))
        return ("has no rook on it" in fact["sentence"]) != held
    return True


def move_kind(board, move):
    return "pawns" if board.piece_at(move.from_square).piece_type == chess.PAWN else "pieces"


def good(board, lines):
    best = chance(lines[0]["score"], board.turn)
    return [chess.Move.from_uci(line["moves"][0]) for line in lines if best - chance(line["score"], board.turn) < 5]


def good_kind(board, lines):
    kinds = {move_kind(board, move) for move in good(board, lines)}
    return "either" if len(kinds) > 1 else kinds.pop()


def deed_holds(root, deed, line):
    """Whether one of the side's first three moves of the best line does it."""
    name, detail = deed["name"], deed["detail"]
    board = root.copy(stack=False)
    me = root.turn
    moved = set()
    captured_on = None
    for ply, move in enumerate(line[:5]):
        if ply % 2 == 0:
            piece = board.piece_at(move.from_square)
            taken = board.piece_at(move.to_square)
            reply = line[ply + 1] if ply + 1 < len(line) else None
            quiet = not board.is_capture(move)
            fresh = (quiet and move.from_square not in moved and is_idle(root, move.from_square)
                     and on_start(root, move.from_square))
            pawn_step = piece.piece_type == chess.PAWN and not board.is_capture(move)
            if name == "bringsOut" and fresh and chess.square_name(move.from_square) == detail:
                return True
            if (name == "takesFile" and piece.piece_type == chess.ROOK and quiet and rank(move.to_square, me) == 0
                    and chess.FILE_NAMES[chess.square_file(move.to_square)] == detail
                    and not any(chess.square_file(p) == chess.square_file(move.to_square)
                                for p in board.pieces(chess.PAWN, me))):
                return True
            if name == "breaks" and pawn_step and move.uci() == detail and is_break(board, move):
                return True
            if name == "pushesPasser" and pawn_step and is_passed(board, move.from_square, me):
                if chess.square_name(move.to_square) == detail:
                    return True
            if (name == "gainsSpace" and pawn_step and rank(move.to_square, me) >= 3
                    and not is_break(board, move) and not is_passed(board, move.from_square, me)):
                return True
            if (name == "trades" and captured_on != move.to_square and taken and taken.piece_type != chess.PAWN
                    and piece.piece_type != chess.KING
                    and VALUE[piece.piece_type] == VALUE[taken.piece_type]
                    and reply and reply.to_square == move.to_square
                    and detail == f"{NAMES[piece.piece_type]} {NAMES[taken.piece_type]}"):
                return True
            if name == "kingComes" and piece.piece_type == chess.KING and is_endgame(board):
                def off(square):
                    return max(abs(2 * chess.square_file(square) - 7), abs(2 * chess.square_rank(square) - 7))
                if off(move.to_square) < off(move.from_square):
                    return True
            if name == "closesIn" and piece.piece_type in OFFICERS:
                king = board.king(not me)
                def aims(position, square):
                    return any(chess.square_distance(s, king) == 1 for s in position.attacks(square))
                if not aims(board, move.from_square) and aims(after(board, move), move.to_square):
                    return True
            moved.update((move.from_square, move.to_square))
        captured_on = move.to_square if board.is_capture(move) else None
        board.push(move)
    return False


def check(entry):
    board = chess.Board(entry["fen"])
    false = []
    if board.is_check():
        false.append("read a position in check")
    for fact in entry["facts"]:
        if not fact_holds(board, fact) or not sentence_holds(board, fact):
            false.append(fact["sentence"])
    lines = entry["lines"]
    if entry.get("moves") and entry["moves"] != good_kind(board, lines):
        false.append(f"good moves: {entry['moves']}")
    if "best move here is" in entry["summary"] and len(good(board, lines)) != 1:
        false.append("one best move")
    if "top moves here are" in entry["summary"] and len(good(board, lines)) < 2:
        false.append("several top moves")
    if entry.get("playedKind"):
        played = move_kind(board, chess.Move.from_uci(entry["played"]))
        if played != entry["playedKind"] or played == entry.get("moves"):
            false.append(f"played: {entry['playedKind']}")
    best = [chess.Move.from_uci(uci) for uci in lines[0]["moves"]] if lines else []
    for deed in entry["deeds"]:
        if not deed_holds(board, deed, best):
            false.append(deed["sentence"])
    return false


def main():
    entries = json.load(open(sys.argv[1]))
    claims = sum(len(e["facts"]) + len(e["deeds"]) + bool(e.get("moves")) + bool(e.get("playedKind")) for e in entries)
    wrong = [(e["game"], e["ply"], e["fen"], f) for e in entries for f in check(e)]
    for row in wrong[:40]:
        print("FALSE", *row)
    print(f"{len(entries)} readings, {claims} claims, {len(wrong)} not confirmed")
    sys.exit(1 if wrong else 0)


if __name__ == "__main__":
    main()
