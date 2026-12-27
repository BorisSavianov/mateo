"""Makes a small puzzle file in Lichess's format for the tests: mates in one and two from random games.

usage: make-test-puzzles.py <output.csv>

The themes are true for mateIn1 and mateIn2. The pattern on each is made up, so that the tests have some.
"""
import csv, random, sys
import chess

random.seed(9)
NAMES = ["fork", "pin", "skewer", "backRankMate", "hangingPiece", "sacrifice", "deflection"]


def mates(board):
    found = []
    for move in list(board.legal_moves):
        board.push(move)
        if board.is_checkmate():
            found.append(move)
        board.pop()
    return found


def mate_in_two(board):
    """The only first move that mates by force in two, with a reply and the end, or nothing."""
    lines = []
    for move in list(board.legal_moves):
        if not board.gives_check(move):
            continue  # quicker, and enough
        board.push(move)
        answers = []
        for reply in list(board.legal_moves):
            board.push(reply)
            ends = mates(board)
            board.pop()
            if not ends:
                answers = []
                break
            answers.append((len(ends), reply, ends[0]))
        board.pop()
        if answers:
            lines.append([move, *min(answers, key=lambda a: (a[0], a[1].uci()))[1:]])
    return lines[0] if len(lines) == 1 else None


one, two, seen = [], [], set()
while len(one) < 70 or len(two) < 50:
    board = chess.Board()
    while not board.is_game_over() and board.fullmove_number < 60:
        before, moves = board.fen(), list(board.legal_moves)
        takes = [m for m in moves if board.is_capture(m)]
        board.push(random.choice(takes if takes and random.random() < 0.3 else moves))
        if board.fen().split()[0] in seen or board.is_game_over():
            continue
        ends = mates(board)
        if len(ends) == 1 and len(one) < 70:
            one.append((before, [board.peek(), ends[0]], "mateIn1 oneMove"))
            break
        if not ends and len(two) < 50 and (line := mate_in_two(board)):
            two.append((before, [board.peek(), *line], "mateIn2 short"))
            break
    seen.add(board.fen().split()[0])
puzzles = one + two
random.shuffle(puzzles)
with open(sys.argv[1], "w", newline="") as file:
    out = csv.writer(file, lineterminator="\n")
    out.writerow("PuzzleId FEN Moves Rating RatingDeviation Popularity NbPlays Themes GameUrl OpeningTags".split())
    for number, (fen, moves, themes) in enumerate(puzzles):
        out.writerow([f"t{number:04}", fen, " ".join(m.uci() for m in moves), 600 + number * 10, 75 + number % 15, 85 + number % 16, 300 + number,
                      f"{themes} mate {NAMES[number % len(NAMES)]}", "", ""])
