#!/usr/bin/env python3
"""The second program: checks the proof behind every reason the app gives, and looks for a false one.

It shares no code with the app or with the experiments. It works from the wording of data reference, section 15, with
python-chess, and reads the same stored lines itself. Run it from the repository root with python-chess 2.0.0:

    REASONS_OUT=/path/reasons.json swift test -c release --package-path Modules --filter RealReasonTests
    python3 -B Scripts/check-reasons.py /path/reasons.json

It ends with a failure if any reason is false.
"""

import collections
import json
import math
import re
import sys
from pathlib import Path

import chess

ROOT = Path(__file__).resolve().parent.parent
VALUE = {chess.PAWN: 1, chess.KNIGHT: 3, chess.BISHOP: 3, chess.ROOK: 5, chess.QUEEN: 9, chess.KING: 0}
NAME = {chess.PAWN: "pawn", chess.KNIGHT: "knight", chess.BISHOP: "bishop", chess.ROOK: "rook",
        chess.QUEEN: "queen", chess.KING: "king"}
SLIDERS = (chess.BISHOP, chess.ROOK, chess.QUEEN)


class Untrue(Exception):
    pass


def need(condition, message):
    if not condition:
        raise Untrue(message)


def weight(piece_type):
    """For comparing pieces: the king is worth more than anything."""
    return 100 if piece_type == chess.KING else VALUE[piece_type]


def balance(board, side):
    return sum(VALUE[piece.piece_type] * (1 if piece.color == side else -1) for piece in board.piece_map().values())


def moves_of(board, line):
    """The line as moves, up to the first one that can't be played."""
    board, moves = board.copy(stack=False), []
    for text in line:
        move = chess.Move.from_uci(text)
        if move not in board.legal_moves:
            break
        board.push(move)
        moves.append(move)
    return moves


def after(board, moves):
    board = board.copy(stack=False)
    for move in moves:
        board.push(move)
    return board


def exchange(board, square):
    """What the side to move can win by taking on this square, choosing its piece freely, both sides free to stop."""
    victim = board.piece_type_at(square)
    best = 0
    if victim is None:
        return 0
    for move in board.legal_moves:
        if move.to_square == square:
            board.push(move)
            best = max(best, VALUE[victim] - exchange(board, square))
            board.pop()
    return best


def quiet(board):
    if board.is_check():
        return False
    for move in list(board.legal_moves):
        if not board.is_capture(move):
            continue
        taken = chess.PAWN if board.is_en_passant(move) else board.piece_type_at(move.to_square)
        gain = VALUE[taken] + (VALUE[move.promotion] - 1 if move.promotion else 0)
        board.push(move)
        gain -= exchange(board, move.to_square)
        board.pop()
        if gain > 0:
            return False
    return True


def count(start, moves):
    """The last quiet point within ten half-moves, as (half-moves, balance for the side that moves first), or None."""
    board, found = start.copy(stack=False), None
    for number, move in enumerate(moves[:10], 1):
        board.push(move)
        value = balance(board, start.turn) - balance(start, start.turn)
        if not any(board.legal_moves):
            return number, value
        if number >= 2 and quiet(board):
            found = number, value
    return found


def forces_mate(board, moves_left, only_checks):
    """Whether the side to move can force mate within this many of its own moves. Searched, not taken on trust."""
    ordered = sorted(board.legal_moves, key=lambda move: not board.gives_check(move))
    for move in ordered:
        check = board.gives_check(move)
        if (only_checks or moves_left == 1) and not check:
            break
        board.push(move)
        if board.is_checkmate():
            forced = True
        elif moves_left == 1 or not any(board.legal_moves) or board.is_insufficient_material():
            forced = False
        else:
            forced = True
            for reply in list(board.legal_moves):
                board.push(reply)
                forced = forces_mate(board, moves_left - 1, only_checks)
                board.pop()
                if not forced:
                    break
        board.pop()
        if forced:
            return True
    return False


class Source:
    """One slip or good move as the experiments stored it: the position, the move, and the lines and scores."""

    def __init__(self, record, games, candidates):
        self.kind = record["kind"]
        if self.kind == "slip":
            game, index = games[record["game"]], record["index"]
            self.board = chess.Board(game["f"][index])
            self.move = chess.Move.from_uci(game["u"][index])
            now, then = game["a"][index], game["a"][index + 1]
            side = self.board.turn
            self.best = now["1"]["pv"]
            self.played = [self.move.uci()] + (then["1"]["pv"] if then else [])
            self.before_score = (now["1"]["k"], now["1"]["v"])
            # From the mover's side: the next position's score is the opponent's.
            self.after_score = (then["1"]["k"], -then["1"]["v"]) if then else None
        else:
            candidate = candidates[record["index"]]
            self.board = chess.Board(candidate["f"])
            self.move = chess.Move.from_uci(candidate["u"])
            lines = [((kind, value), pv) for kind, value, pv in candidate["l"]]
            index = next(i for i, line in enumerate(lines) if line[1][0] == candidate["u"])
            self.own = lines[index]
            others = [line for i, line in enumerate(lines) if i != index]
            self.rest = max(others, key=lambda line: chance(line[0]))


def chance(score):
    kind, value = score
    if kind == "mate":
        return 100.0 if value > 0 else 0.0
    value = max(-1000, min(1000, value))
    return 50 + 50 * (2 / (1 + math.exp(-0.00368208 * value)) - 1)


def check_line(source, claimed, stored, name):
    """The app's line must be the stored one, or its beginning."""
    need(claimed["moves"] == stored[: len(claimed["moves"])], f"{name} line isn't the stored line")
    moves = moves_of(source.board, claimed["moves"])
    need(len(moves) == len(claimed["moves"]), f"{name} line has an illegal move")
    return moves


def check_count(source, claimed, stored, name):
    moves = check_line(source, claimed, stored, name)
    # The app keeps at most ten half-moves of the stored line.
    need(claimed["moves"] == stored[: len(moves_of(source.board, stored[:10]))], f"{name} line was cut short")
    found = count(source.board, moves)
    need(found is not None, f"{name} line never comes to rest")
    need(found == (claimed["counted"], claimed["balance"]),
         f"{name} line counts {found}, not {(claimed['counted'], claimed['balance'])}")
    return moves, found


def check_mate(source, record, stats):
    claim, n = record["claim"]["type"], record["claim"]["moves"]
    side = source.board.turn
    need(1 <= n <= 6, "mate longer than six")
    if claim == "allowsMate":
        need(source.after_score == ("mate", -n), "the score doesn't say mate against the player")
        stored, attacker, board = source.played, not side, after(source.board, [source.move])
    elif claim == "missesMate":
        need(source.before_score == ("mate", n), "the score doesn't say the player had a mate")
        need(not (source.after_score and source.after_score[0] == "mate" and source.after_score[1] > 0),
             "the player still mates")
        stored, attacker, board = source.best, side, source.board
    elif claim == "forcesMate":
        need(source.own[0] == ("mate", n), "the score doesn't say the move mates")
        stored, attacker, board = source.own[1], side, source.board
    else:
        need(source.rest[0] == ("mate", -n), "the score doesn't say the next best move gets mated")
        need(not (source.own[0][0] == "mate" and source.own[0][1] < 0), "the move gets mated too")
        stored, attacker = source.rest[1], not side
        board = after(source.board, [chess.Move.from_uci(stored[0])])

    moves = check_line(source, record["line"], stored, "mate")
    end = after(source.board, moves)
    need(end.is_checkmate() and end.turn != attacker, "the line doesn't end in that mate")
    mating = sum(1 for index in range(len(moves)) if (index % 2 == 0) == (attacker == side))
    need(mating == n, f"the line mates in {mating}, not {n}")

    # Beyond the engine's word: search for the forced mate. Checks only is quick and proves it where it succeeds.
    board = board.copy(stack=False)
    if forces_mate(board, n, only_checks=True) or (n <= 3 and forces_mate(board, n, only_checks=False)):
        stats["mates proved forced by search"] += 1
    else:
        need(n > 3, "no forced mate of this length exists")
        stats["mates shown by the line but not searched in full"] += 1
    if claim == "avoidsMate":
        mine = after(source.board, [source.move])
        need(not forces_mate(mine, min(n, 3), only_checks=False), "the move doesn't avoid the mate")


def check_pieces(source, record, gainer, board_start, moves, counted, value):
    """The named pieces must add up to the points, and the side that gains must really take them."""
    taken = [chess.PIECE_SYMBOLS.index(letter) for letter in record["claim"]["taken"]]
    given = [chess.PIECE_SYMBOLS.index(letter) for letter in record["claim"]["given"]]
    promotes = any(move.promotion for move in moves[:counted])
    if promotes:
        need(not taken and not given, "pieces named although a pawn promotes")
        return
    need(sum(VALUE[p] for p in taken) - sum(VALUE[p] for p in given) == value, "the pieces don't add up")
    board, captured = board_start.copy(stack=False), {True: [], False: []}
    for move in moves[:counted]:
        if board.is_capture(move):
            kind = chess.PAWN if board.is_en_passant(move) else board.piece_type_at(move.to_square)
            captured[board.turn].append(kind)
        board.push(move)
    for kinds, side in ((taken, gainer), (given, not gainer)):
        have = collections.Counter(captured[side])
        need(not (collections.Counter(kinds) - have), "a named piece is never taken")


def words(taken, given):
    def listing(letters):
        kinds = collections.Counter(chess.PIECE_SYMBOLS.index(letter) for letter in letters)
        numbers = ["", "a", "two", "three", "four", "five", "six", "seven", "eight"]
        parts = [f"{numbers[n]} {NAME[kind]}{'s' if n > 1 else ''}" for kind, n in
                 sorted(kinds.items(), reverse=True)]
        return parts[0] if len(parts) == 1 else ", ".join(parts[:-1]) + " and " + parts[-1]

    if not taken:
        return "material"
    if taken == ["r"] and given in (["n"], ["b"]):
        return "the exchange"
    return listing(taken) if not given else f"{listing(taken)} for {listing(given)}"


def check_material(source, record):
    claim = record["claim"]["type"]
    side = source.board.turn
    if claim in ("loses", "misses"):
        shown, other = (source.played, source.best) if claim == "loses" else (source.best, source.played)
        moves, (counted, value) = check_count(source, record["line"], shown, claim)
        _, (_, other_value) = check_count(source, record["other"], other, "compared")
        lost = value if claim == "loses" else other_value
        better = other_value if claim == "loses" else value
        need(better - lost >= 1, "the best line isn't a point better")
        need((lost < 0) == (claim == "loses"), "loses and misses the wrong way round")
        if source.after_score and source.after_score[0] == "mate" and source.after_score[1] < 0:
            need(claim == "loses", "material offered as the reason although the move allows a mate")
        gainer = not side if claim == "loses" else side
        check_pieces(source, record, gainer, source.board, moves, counted, -value if claim == "loses" else value)
        start = 1 if claim == "loses" else 0
        summary = "Loses " if claim == "loses" else "Misses winning "
    else:
        shown, other = (source.own[1], source.rest[1]) if claim == "wins" else (source.rest[1], source.own[1])
        moves, (counted, value) = check_count(source, record["line"], shown, claim)
        _, (_, other_value) = check_count(source, record["other"], other, "compared")
        mine = value if claim == "wins" else other_value
        theirs = other_value if claim == "wins" else value
        need(mine - theirs >= 1, "the move's line isn't a point better")
        need((mine > 0) == (claim == "wins"), "wins and saves the wrong way round")
        need(source.own[0][0] != "mate" and source.rest[0][0] != "mate", "material told although a mate decides")
        if claim == "wins":
            check_pieces(source, record, side, source.board, moves, counted, value)
            summary = "Wins "
        else:
            named = sum(VALUE[chess.PIECE_SYMBOLS.index(p)] for p in record["claim"]["taken"])
            need(not record["claim"]["given"], "a save with something given")
            if record["claim"]["taken"]:
                kept = after(source.board, moves_of(source.board, record["other"]["moves"][: record["other"]["counted"]]))
                for kind in chess.PIECE_TYPES:
                    need(len(kept.pieces(kind, side)) == len(source.board.pieces(kind, side)),
                         "a piece is named as saved although the move's line gives something up")
                shown = after(source.board, moves[:counted])
                for kind in chess.PIECE_TYPES:
                    cost = len(source.board.pieces(kind, side)) - len(shown.pieces(kind, side))
                    said = record["claim"]["taken"].count(chess.piece_symbol(kind))
                    need(said <= cost, f"{said} named as saved, {cost} at risk")
            summary = "Saves "
        start = 0
    expected = summary + words(record["claim"]["taken"], record["claim"]["given"]) + "."
    need(record["summary"] == expected, f"summary says {record['summary']!r}, expected {expected!r}")
    return moves, start


def targets(board, square, loser):
    """What the piece on `square` threatens: the king, something worth more, or something not protected."""
    piece = board.piece_type_at(square)
    without = board.copy(stack=False)
    without.remove_piece_at(square)
    found = []
    for target in board.attacks(square):
        other = board.piece_at(target)
        if other and other.color == loser and other.piece_type != chess.PAWN and (
                other.piece_type == chess.KING or weight(other.piece_type) > weight(piece)
                or not without.attackers(loser, target)):
            found.append(target)
    return found


def check_pattern(source, record, moves, start):
    pattern = record["pattern"]
    board = after(source.board, moves[:start])
    line = moves[start:][:9]
    winner, loser = board.turn, not board.turn
    boards = [board]
    for move in line:
        boards.append(after(boards[-1], [move]))
    ahead = [balance(b, winner) - balance(source.board, winner) for b in boards]
    end = min(ahead[-1], ahead[-2]) if len(line) > 1 and len(line) % 2 else ahead[-1]
    need(end >= 1, "the winner doesn't end ahead")

    if pattern == "promotion":
        need(any(move.promotion for move in line[::2]), "nothing promotes")
        return

    keys = [i for i in range(0, len(line), 2) if boards[i].is_capture(line[i]) and min(ahead[i + 1:]) >= 1]
    need(keys, "no deciding capture")
    key = keys[0]
    rows = {"leftUnprotected": 0, "cheaperPiece": 0, "attackedMore": 0, "pinnedProtector": 0}
    need(key == rows.get(pattern, 2), f"the deciding capture is move {key // 2 + 1}")

    first = line[0]
    last = line[key]
    square = last.to_square
    victim = boards[key].piece_at(square)
    need(victim and victim.color == loser, "nothing is taken where the capture lands")

    if key == 0:
        taker = board.piece_type_at(first.from_square)
        landed = boards[1]
        if pattern == "leftUnprotected":
            need(not landed.attackers(loser, square), "something protects it")
        elif pattern == "cheaperPiece":
            need(weight(victim.piece_type) > weight(taker), "the taker isn't worth less")
        else:
            need(exchange(board.copy(stack=False), square) >= 1, "the exchange wins nothing")
        if pattern == "pinnedProtector":
            pinned = [p for p in board.attackers(loser, square)
                      if board.is_pinned(loser, p) and square not in board.pin(loser, p)]
            need(pinned, "no protector is pinned")
        return

    then = boards[1]
    moved = first.to_square
    piece = then.piece_type_at(moved)
    reply = line[1]
    checkers = then.checkers()
    waited = reply.from_square != square and reply.to_square != square and then.piece_at(square) == victim
    sees = square in then.attacks(last.from_square)

    if pattern == "doubleCheck":
        need(len(checkers) == 2, "not two checks")
    elif pattern == "fork":
        found = targets(then, moved, loser)
        need(last.from_square == moved and waited and len(found) >= 2 and square in found, "not a fork")
    elif pattern == "discoveredCheck":
        king = then.king(loser)
        need(any(c != moved and first.from_square in chess.SquareSet(chess.between(c, king)) for c in checkers),
             "no check is discovered")
    elif pattern == "discoveredAttack":
        need(last.from_square != moved and waited and sees and then.piece_type_at(last.from_square) in SLIDERS
             and first.from_square in chess.SquareSet(chess.between(last.from_square, square)),
             "no attack is discovered")
    elif pattern == "skewer":
        between = chess.SquareSet(chess.between(moved, square))
        front = then.piece_at(reply.from_square)
        need(piece in SLIDERS and last.from_square == moved and waited and reply.from_square in between
             and reply.from_square in then.attacks(moved) and front and front.color == loser
             and weight(front.piece_type) >= weight(victim.piece_type)
             and all(s == reply.from_square or not then.piece_at(s) for s in between), "not a skewer")
    elif pattern == "protectorRemoved":
        need(board.is_capture(first) and waited and board.piece_at(square) == victim
             and square in board.attacks(moved), "no protector was taken")
    elif pattern == "pin":
        need(waited, "the piece wasn't there")
        behind = []
        for pinner in then.attackers(winner, square):
            if then.piece_type_at(pinner) not in SLIDERS:
                continue
            removed = then.copy(stack=False)
            removed.remove_piece_at(square)
            for other in removed.attacks(pinner) & chess.SquareSet(chess.ray(pinner, square)):
                beyond = square in chess.SquareSet(chess.between(pinner, other))
                target = then.piece_at(other)
                if beyond and target and target.color == loser \
                        and weight(target.piece_type) > weight(victim.piece_type) \
                        and weight(target.piece_type) > weight(then.piece_type_at(pinner)):
                    behind.append(other)
        need(behind, "nothing holds it in front of something worth more")
    elif pattern == "trappedPiece":
        need(victim.piece_type != chess.PAWN and then.attackers(winner, square) and not then.is_check()
             and not then.is_pinned(loser, square) and reply.from_square != square, "can't be trapped")
        for move in [m for m in then.legal_moves if m.from_square == square]:
            gained = VALUE[then.piece_type_at(move.to_square)] if then.piece_at(move.to_square) else 0
            tried = after(then, [move])
            need(exchange(tried, move.to_square) - gained >= 2, f"{move.uci()} saves the piece")
    elif pattern == "checkWinsTime":
        need(checkers and waited and sees, "no check gains the time")
    elif pattern == "twoThreats":
        need(waited and sees and any(t != square for t in targets(then, moved, loser)), "only one threat")
    else:
        raise Untrue(f"unknown pattern {pattern}")


def check_marks(source, record):
    marks, points = record["marks"], record["points"]
    need(len(marks) <= 3 and len(points) == len(marks), "marks and points don't match")
    line = moves_of(source.board, record["line"]["moves"])
    need(len(line) == len(record["line"]["moves"]), "the line has an illegal move")
    for mark, point in zip(marks, points):
        board = after(source.board, line[: mark["ply"]])
        piece = board.piece_at(chess.parse_square(mark["square"]))
        need(piece and piece.symbol() == mark["piece"], f"no {mark['piece']} on {mark['square']}")
        need(mark["square"] in point, f"point doesn't name its square: {point}")
        # Every piece a sentence places on a square is one of the numbered ones.
        for name, square in re.findall(r"(pawn|knight|bishop|rook|queen|king) on ([a-h][1-8])", point):
            need(any(m["square"] == square and chess.piece_name(chess.Piece.from_symbol(m["piece"]).piece_type) == name
                     for m in marks), f"wrong piece named: {point}")
        # A sentence built on a move of the line must use the move as it is written there.
        said = re.match(r"(?:After (\S+), |Then )?(\S+) takes the (\w+)(?: on [a-h][1-8])?\.$", point)
        if said:
            move = line[mark["ply"]]
            need(board.san(move) == said[2] and board.is_capture(move), f"wrong move named: {point}")
            need(said[3] == NAME[piece.piece_type], f"wrong piece named: {point}")
        if point.startswith("After "):
            need(point.startswith(f"After {source.board.san(line[0])}, "), f"wrong first move named: {point}")


def check(record, games, candidates, stats):
    source = Source(record, games, candidates)
    need(source.board.fen().split()[:4] == record["fen"].split()[:4], "not the same position")
    claim = record["claim"]["type"]
    if source.kind == "slip":
        need(claim in ("allowsMate", "missesMate", "loses", "misses"), "not a claim about a slip")
        need(source.best[0] != source.move.uci(), "the engine's own move called a slip")
    else:
        need(claim in ("forcesMate", "avoidsMate", "wins", "saves"), "not a claim about a good move")
    check_marks(source, record)
    if claim.endswith("Mate"):
        need(record["pattern"] is None, "a mate with a pattern")
        check_mate(source, record, stats)
        verbs = {"allowsMate": "Allows", "missesMate": "Misses", "forcesMate": "Forces", "avoidsMate": "Avoids"}
        need(record["summary"] == f"{verbs[claim]} mate in {record['claim']['moves']}.", "wrong summary")
    else:
        moves, start = check_material(source, record)
        if record["pattern"]:
            need(claim != "saves", "a pattern for what is saved")
            check_pattern(source, record, moves, start)


def main():
    reasons = json.load(open(sys.argv[1]))
    games = json.load(open(ROOT / "docs/experiments/phase5/results/lines.json"))
    candidates = json.load(open(ROOT / "docs/experiments/phase8/good.json"))
    stats, checked, false = collections.Counter(), collections.Counter(), []
    patterns = collections.Counter()
    for record in reasons:
        try:
            check(record, games, candidates, stats)
        except Untrue as problem:
            where = record.get("game", ""), record["index"]
            false.append(f"{record['kind']} {where}: {record['claim']['type']} {record['pattern']}: {problem}")
        checked[record["kind"]] += 1
        patterns[record["pattern"] or record["claim"]["type"]] += 1
    print("reasons checked:", dict(checked))
    print("by pattern, or claim where there is none:", dict(sorted(patterns.items(), key=lambda item: -item[1])))
    print(dict(stats))
    print("false:", len(false))
    for line in false:
        print("  ", line)
    sys.exit(1 if false else 0)


if __name__ == "__main__":
    main()
