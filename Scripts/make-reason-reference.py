#!/usr/bin/env python3
"""Records what the test programs of Phases 5 and 8 said about each slip and each good move.

Writes Modules/Tests/ReviewTests/ReasonReference.swift, which RealReasonTests compares the app's reasons with. The
verdicts come from the experiments' own code (motifs2.py and goodwhy.py), not from a copy of it.

Run it from the repository root with python-chess 2.0.0:  python3 -B Scripts/make-reason-reference.py
"""

import collections
import contextlib
import io
import json
import runpy
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PHASE5 = ROOT / "docs/experiments/phase5"
PHASE8 = ROOT / "docs/experiments/phase8"
OUTPUT = ROOT / "Modules/Tests/ReviewTests/ReasonReference.swift"


def run(script, *arguments):
    """Runs an experiment's script as its own command line would, and returns what it defined."""
    sys.argv = [str(script), *map(str, arguments)]
    with contextlib.redirect_stdout(io.StringIO()):
        return runpy.run_path(str(script), run_name="__main__")


def slips():
    found = run(PHASE5 / "scripts/motifs2.py", PHASE5 / "results/why.json", PHASE5 / "results/lines.json",
                PHASE5 / "scripts")
    records, games, pattern = found["R"], found["G"], found["pattern"]
    lines = []
    for record in records:
        if record["legal"] < 2 or record["loss"] < 5:
            continue
        game, index = games[record["g"]], record["i"]
        best, after = game["a"][index], game["a"][index + 1]
        mover = found["chess"].Board(record["fen"]).turn
        label = "blunder" if record["loss"] >= 20 else "mistake" if record["loss"] >= 10 else "inaccuracy"
        why = record["why"]
        # The same choices as in the loop at the end of motifs2.py.
        if "mate in" in why:
            verdict = why.rsplit(" ", 1)[0]
        elif not after:
            verdict = "-"
        else:
            lost = won = None
            if record["mp"] <= -1 and record["mp"] < record["mb"]:
                lost = pattern(game["f"][index + 1], after["1"]["pv"], not mover)
            if not lost and record["mb"] >= 1 and record["mb"] > record["mp"]:
                won = pattern(record["fen"], best["1"]["pv"], mover)
            if lost:
                verdict = "loses: " + lost[0]
            elif won:
                verdict = "misses: " + won[0]
            else:
                verdict = "material, not named" if record["mb"] - record["mp"] >= 1 else "-"
        lines.append(f'{record["g"]} {index} {label} {verdict}')
    return lines


def good_moves():
    found = run(PHASE8 / "goodwhy.py", PHASE8 / "good.json", PHASE5 / "scripts")
    verdicts = {}
    for kind, examples in found["ex"].items():
        for record, _, _, name, _, _ in examples:
            verdicts[record["f"], record["u"]] = (kind, name[0] if name else "")
    lines = []
    for index, record in enumerate(json.load(open(PHASE8 / "good.json"))):
        kind, name = verdicts.get((record["f"], record["u"]), ("label not confirmed", ""))
        lines.append(f'{index} {record["k"]} {kind}|{name}')
    return lines


def main():
    found = slips()
    good = good_moves()
    OUTPUT.write_text(
        "// Written by Scripts/make-reason-reference.py from docs/experiments. Do not edit.\n"
        "// One slip a line: game, half-move from 0, label and the test program's verdict.\n\n"
        'let referenceSlips = """\n' + "\n".join(found) + '\n"""\n\n'
        "// One candidate of Phase 8 a line: its place in good.json, label, verdict and pattern.\n\n"
        'let referenceGoodMoves = """\n' + "\n".join(good) + '\n"""\n')
    print(len(found), "slips;", len(good), "good-move candidates")
    print(collections.Counter(line.split(" ", 3)[3] != "-" for line in found))
    print(collections.Counter(line.split(" ", 2)[2].split("|")[0] for line in good))


if __name__ == "__main__":
    main()
