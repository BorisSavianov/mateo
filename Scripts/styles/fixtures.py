"""Makes Modules/Tests/EnginesTests/Fixtures/styles.json: how much each legal move is in the aggressive and the
solid style, worked out by the program that measured the styles in Phase 5 (docs/experiments/phase5/scripts/style.py).

usage: fixtures.py <docs/experiments/phase5/results/lines.json or a text file of moves> <output.json>

Needs python-chess. The text file holds one game per line, as moves such as e2e4 after a letter for the side.
"""
import json, random, sys
import chess

V = {1: 1, 2: 3, 3: 3, 4: 5, 5: 9, 6: 0}
def ring(b, c): k = b.king(c); return b.attacks(k) | chess.SquareSet([k])
def aim(b, c): r = ring(b, not c); return sum(len(b.attacks(s) & r) for s in chess.SquareSet(b.occupied_co[c]))
def cover(b, c):
    k = b.king(c); f, r = chess.square_file(k), chess.square_rank(k); d = 1 if c else -1
    return sum(any(0 <= r + d * j <= 7 and b.piece_at(chess.square(x, r + d * j)) == chess.Piece(1, c) for j in (1, 2)) for x in range(max(0, f - 1), min(7, f + 1) + 1)) if (r if c else 7 - r) <= 1 else 0
def even(b, m): p = b.piece_type_at(m.to_square); return b.is_capture(m) and p and p > 1 and abs(V[p] - V[b.piece_type_at(m.from_square)]) <= 0 and bool(b.attackers(not b.turn, m.to_square))
def points(b, m, style):
    c = b.turn
    if style == "aggressive":
        a0 = aim(b, c); t = even(b, m); q = b.piece_type_at(m.from_square); b.push(m); a = aim(b, c); chk = b.is_check(); b.pop()
        return (1 if chk else 0) + max(-1, min(1, (a - a0) / 3)) - (1 if t and q == 5 else .5 if t else 0)
    t = even(b, m); s0 = cover(b, c); cas = b.is_castling(m); a0 = aim(b, not c); b.push(m); s = cover(b, c); a = aim(b, not c); b.pop()
    return (1 if t else 0) + (1.5 if cas else 0) + .7 * (s - s0 if not cas else 0) + max(-1, min(1, (a0 - a) / 3))

random.seed(4)
found = {"castling": [], "even": [], "check": [], "any": []}
for line in open(sys.argv[1]):
    board = chess.Board()
    for text in line.split()[1:]:
        moves = list(board.legal_moves)
        kind = ("castling" if any(board.is_castling(m) for m in moves) else "even" if any(even(board, m) for m in moves)
                else "check" if any(board.gives_check(m) for m in moves) else "any")
        found[kind].append(board.fen(en_passant="legal"))
        board.push_uci(text)
out = []
for kind, fens in found.items():
    for fen in random.sample(sorted(set(fens)), 30):
        board = chess.Board(fen)
        out.append({"position": fen, "moves": {m.uci(): [round(points(board, m, "aggressive"), 6), round(points(board, m, "solid"), 6)]
                                               for m in board.legal_moves}})
json.dump(out, open(sys.argv[2], "w"), separators=(",", ":"))
print(len(out), "positions", sum(len(o["moves"]) for o in out), "moves")
