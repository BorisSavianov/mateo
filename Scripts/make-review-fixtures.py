#!/usr/bin/env python3
"""Writes Modules/Tests/ReviewTests/RealGames.swift: the 120 real games of Phase 5 with their stored scores, and
what their labels, accuracy, key moments and puzzles must be.

This is the separate program that Review has to agree with. It writes out sections 14 and 16 of
docs/plans/chess-data-reference.md again with python-chess (tested with 2.0.0), and takes the exchange and risk
functions from docs/experiments/phase5/scripts. It stops if the figures it reads from lines.json aren't those in
why.json. (why.json holds no labels, only the figures they come from.)

Where the rules have changed since the Phase 5 scripts ran, counted on these 8,326 moves:

- Scores beyond ten pawns count as ten (section 1). labels.py didn't cap them: 4 labels change, one inaccuracy
  and three Best moves become unlabelled.
- Missed win comes before Blunder and Mistake (section 14). labels.py has no such row, so 36 of its 454 blunders
  and 51 of its 510 mistakes are missed wins here. praise.py's third variant is the rule that stayed.
- Strong and Brilliant need the second pass to agree (section 14). Its rules hold for 52 moves as Strong and it
  agrees with 45. Of the moves shown as Strong candidates, 41 of 48 stay, and of the Brilliant ones 5 of 6.
- Brilliant asks for Risk (section 14), as in brill4.py and brill5.py. praise.py asked for material given in the
  engine's line: each finds 6 moves here, and only 2 are the same.
- A puzzle needs the second move 20 points worse (section 16). clamp.py counted with 35.
- The Opening row (section 14) has no script. There's no opening list yet, so none is used here.
- Maia-3's chance is stored in thousandths (section 3). No label changes because of it.

usage: python3 -I make-review-fixtures.py
"""
import collections
import json
import math
import sys
from pathlib import Path

import chess

ROOT = Path(__file__).resolve().parent.parent
PHASE5 = ROOT / "docs/experiments/phase5"
sys.dont_write_bytecode = True
sys.path.insert(0, str(PHASE5 / "scripts"))
sys.argv = sys.argv[:1] + ["", "", str(PHASE5 / "scripts")]  # brill4 reads its third argument while being imported
from brill4 import risk  # noqa: E402

games = json.load(open(PHASE5 / "results/lines.json"))
rows = json.load(open(PHASE5 / "results/why.json"))
deep = {(x["f"], x["u"]): x["l"] for x in json.load(open(ROOT / "docs/experiments/phase8/good.json"))}


def from_white(score, turn):
    """A stored score: centipawns or "#n" from White's side."""
    kind, value = score
    value = value if turn else -value
    return f"#{value}" if kind == "mate" else value


def chance(score, white, cap=True):
    if isinstance(score, str):
        value = 100.0 if int(score[1:]) > 0 else 0.0
    else:
        x = max(-1000, min(1000, score)) if cap else score
        value = 50 + 50 * (2 / (1 + math.exp(-0.00368208 * x)) - 1)
    return value if white else 100 - value


def judge(game, cap=True, thousandths=True):
    """One dict for each move, with its first-pass figures."""
    board, out, previous = chess.Board(game["f"][0]), [], None
    scores = []
    for i, analysis in enumerate(game["a"]):
        turn = chess.Board(game["f"][i]).turn
        if analysis is None:
            scores.append(None)
            continue
        one, two = analysis["1"], analysis.get("2")
        scores.append((from_white((one["k"], one["v"]), turn),
                       None if two is None else from_white((two["k"], two["v"]), turn),
                       one["pv"][0]))

    def at(i, white):
        if scores[i] is None:
            b = chess.Board(game["f"][i])
            return (0.0 if b.turn == white else 100.0) if b.is_checkmate() else 50.0
        return chance(scores[i][0], white, cap)

    for i, uci in enumerate(game["u"]):
        move = chess.Move.from_uci(uci)
        white = board.turn
        before, after = at(i, white), at(i + 1, white)
        best = scores[i] is not None and scores[i][2] == uci
        second = None if scores[i] is None or scores[i][1] is None else chance(scores[i][1], white, cap)
        p = game["p"][i].get(uci, 0)
        found = math.floor(p * 1000 + 0.5) / 1000 if thousandths else p
        capture = board.is_capture(move)
        recapture = False
        if capture and i:
            last = chess.Move.from_uci(game["u"][i - 1])
            recapture = last.to_square == move.to_square and chess.Board(game["f"][i - 1]).is_capture(last)
        r = dict(i=i, uci=uci, fen=board.fen(), white=white, legal=board.legal_moves.count(), before=before,
                 after=after, second=second, best=best, loss=0.0 if best else max(0.0, before - after),
                 found=found, raw=p, check=board.is_check(), promo=bool(move.promotion), recapture=recapture,
                 line=None if scores[i] is None else scores[i][2])
        r["prevloss"] = previous["loss"] if previous else None
        r["prevbefore"] = previous["before"] if previous else None
        previous = r
        out.append(r)
        board.push(move)
    return scores, out


def sacrifice(r):
    b = chess.Board(r["fen"])
    mine = risk(b, chess.Move.from_uci(r["uci"]))
    return mine >= 2 and mine - max(0, min(risk(b, m) for m in list(b.legal_moves))) >= 2


def is_brilliant(r):
    return (not r["check"] and not r["promo"] and not r["recapture"] and (r["best"] or r["loss"] < 2)
            and r["after"] >= 50 and r["second"] is not None and r["second"] < 90 and r["after"] - r["second"] >= 5
            and r["found"] < 1 / 3 and sacrifice(r))


def is_strong(r):
    return (r["best"] and r["second"] is not None and r["before"] - r["second"] >= 10 and r["before"] > 10
            and r["second"] < 90 and not r["recapture"] and r["found"] < 1 / 3)


def confirmed(r, kind, lines):
    """The same rules with the second pass's scores: lines from the position before the move, best first."""
    if lines is None:
        return False
    mine = next((n for n, (_, first) in enumerate(lines) if first == r["uci"]), None)
    others = [chance(s, r["white"]) for n, (s, _) in enumerate(lines) if n != mine]
    if mine is None or not others:
        return False
    me, rest, top = chance(lines[mine][0], r["white"]), max(others), chance(lines[0][0], r["white"])
    if kind == "brilliant":
        return (mine == 0 or top - me < 2) and me >= 50 and rest < 90 and me - rest >= 5
    return mine == 0 and me - rest >= 10 and me > 10 and rest < 90


def label(r, second_pass):
    """The first row that fits. `second_pass` says whether it confirms a row; None means take every candidate."""
    if r["legal"] == 1:
        return "-"
    if (r["before"] >= 75 and r["loss"] >= 10 and r["after"] >= 40 and (r["prevloss"] or 0) >= 10
            and r["after"] >= 100 - r["prevbefore"] - 5):
        return "w"
    if r["loss"] >= 20:
        return "b"
    if r["loss"] >= 10:
        return "m"
    if r["loss"] >= 5:
        return "i"
    if is_brilliant(r) and (second_pass is None or second_pass(r, "brilliant")):
        return "r"
    if is_strong(r) and (second_pass is None or second_pass(r, "strong")):
        return "s"
    if r["best"] and r["second"] is not None and r["before"] - r["second"] >= 5:
        return "t"
    return "-"


def accuracy(game, scores, moves):
    one = [100 if r["loss"] == 0 else min(100, max(0, 103.1668 * math.exp(-0.04354 * r["loss"]) - 3.1669 + 1))
           for r in moves]
    white = [chance(15, True)]
    for i in range(1, len(scores)):
        b = chess.Board(game["f"][i])
        white.append(chance(scores[i][0], True) if scores[i] is not None
                     else (0.0 if b.turn else 100.0) if b.is_checkmate() else 50.0)
    width = min(8, max(2, len(moves) // 10))
    weights = []
    for i in range(len(moves)):
        low = max(0, i + 2 - width)
        window = white[low:low + width]
        mean = sum(window) / len(window)
        weights.append(min(12, max(0.5, math.sqrt(sum((x - mean) ** 2 for x in window) / len(window)))))
    out = []
    for side in (True, False):
        mine = [(a, w) for a, w, r in zip(one, weights, moves) if r["white"] == side]
        weighted = sum(a * w for a, w in mine) / sum(w for _, w in mine)
        harmonic = len(mine) / sum(1 / max(1, a) for a, _ in mine)
        out.append((weighted + harmonic) / 2)
    return out if min(sum(r["white"] == s for r in moves) for s in (True, False)) >= 10 else None


def key_moments(labels, moves):
    praise = [i for i, x in enumerate(labels) if x in "rsw"]
    slips = sorted((i for i, x in enumerate(labels) if x in "bm"), key=lambda i: (-moves[i]["loss"], i))
    chosen = (praise + slips)[:12]
    if not chosen:
        chosen = sorted((i for i, x in enumerate(labels) if x == "i"), key=lambda i: (-moves[i]["loss"], i))[:3]
    return sorted(i + 1 for i in chosen)


def puzzles(labels, moves):
    out = []
    for x, r in zip(labels, moves):
        if x not in "bmw" or r["second"] is None or r["before"] - r["second"] < 20 or r["line"] is None:
            continue
        if r["before"] >= 75 and r["after"] < 75:
            out.append(f"{r['i'] + 1} win {r['line']}")
        elif 40 <= r["before"] < 75 and r["after"] < 25:
            out.append(f"{r['i'] + 1} save {r['line']}")
    return out


fixtures, totals, changes = [], collections.Counter(), collections.defaultdict(list)
for g, game in enumerate(games):
    scores, moves = judge(game)

    # The stored figures of Phase 5 must be what this program reads out of lines.json, before the ten-pawn cap.
    for mine, stored in zip(judge(game, cap=False, thousandths=False)[1], [x for x in rows if x["g"] == g]):
        assert mine["legal"] == stored["legal"] and mine["recapture"] == stored["recap"]
        assert abs(mine["before"] - stored["before"]) < 1e-9 and abs(mine["after"] - stored["after"]) < 1e-9
        assert abs(mine["loss"] - stored["loss"]) < 1e-9 and abs(mine["raw"] - stored["p"]) < 1e-9

    second = {}
    for r in moves:
        found = deep.get((r["fen"], r["uci"]))
        if found:
            turn = chess.Board(r["fen"]).turn
            second[r["i"] + 1] = [(from_white((k, v), turn), pv[0]) for k, v, pv in found]

    every = [label(r, None) for r in moves]
    none = [label(r, lambda r, kind: False) for r in moves]
    real = [label(r, lambda r, kind: confirmed(r, kind, second.get(r["i"] + 1))) for r in moves]
    rated = accuracy(game, scores, moves)
    moments, found_puzzles = key_moments(every, moves), puzzles(none, moves)
    totals.update(real)
    totals.update(f"candidate {x}" for x in every if x in "rs")
    totals["puzzles"] += len(found_puzzles)
    totals["games with a puzzle"] += bool(found_puzzles)
    totals["accuracy shown"] += rated is not None
    totals["more than twelve moments"] += sum(x in "rswbm" for x in every) > 12

    for name, other in (("without the ten-pawn cap", dict(cap=False)), ("Maia unrounded", dict(thousandths=False))):
        for r, before, now in zip(moves, [label(r, None) for r in judge(game, **other)[1]], every):
            if before != now:
                changes[name].append(f"game {g}, half-move {r['i'] + 1}: {before} became {now}, "
                                     f"loss {r['loss']:.1f}, before {r['before']:.1f}")

    fixtures.append({
        "moves": " ".join(game["u"]),
        "scores": " ".join("-" if s is None else f"{s[0]}" if s[1] is None else f"{s[0]},{s[1]}" for s in scores),
        "best": " ".join("-" if s is None else s[2] for s in scores),
        "found": [round(r["found"] * 1000) for r in moves],
        "deep": {str(k): [f"{s} {m}" for s, m in v] for k, v in second.items()},
        "every": "".join(every), "none": "".join(none), "real": "".join(real),
        "accuracy": rated and [round(a, 6) for a in rated],
        "moments": moments,
        "puzzles": found_puzzles,
    })

text = ",\n".join(json.dumps(f, separators=(",", ":")) for f in fixtures)
out = ROOT / "Modules/Tests/ReviewTests/RealGames.swift"
out.write_text("// Written by Scripts/make-review-fixtures.py from docs/experiments. Do not edit.\n"
               "// The 120 games are real games from Lichess, which publishes them as CC0.\n\n"
               f'let realGamesJSON = #"""\n[\n{text}\n]\n"""#\n')

print(f"{len(games)} games, {len(rows)} moves, {out.stat().st_size // 1024} KB")
print(dict(sorted(totals.items())))
for name, list_ in changes.items():
    print(f"{name}: {len(list_)} labels differ")
    for line in list_:
        print("   ", line)
for name in ("without the ten-pawn cap", "Maia unrounded"):
    if name not in changes:
        print(f"{name}: no label differs")
