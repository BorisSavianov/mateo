#!/bin/bash
# all style matches, a few at a time so the computer stays usable
T=$1; run() { "$T/venv/bin/python" -I "$T/p5/scripts/style.py" "$T/scripts" "$T/maia-weights/maia3-23m.pt" $1 $2 $3 $4 7 "$T/review/stockfish" "$T/sf-net/nn-1a298aa575a0.nnue" >> "$T/p5/out/style-$1-$2.txt" 2>&1; }
(run aggressive 1000 200 1.0; run solid 1000 200 1.0) & (run aggressive 1600 200 1.0; run solid 1600 200 1.0) & (run tricky 1000 150 1.0; run tricky 1600 150 1.0) & wait; echo finished > "$T/p5/out/styles-done.txt"
