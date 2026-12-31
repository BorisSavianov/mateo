# The reading on real games

What "What's the plan?" says about the slips of the 120 real Lichess games (CC0), with the app's engine at 3 million
nodes and three lines. Run on 2026-12-31 with `ReadingGate` and held against `Scripts/check-reading.py`, which shares
no code with the app.

## Figures

| Measure | Result | To pass |
|---|---|---|
| Moves that lost 5 points or more | 1,659 | |
| Of them searched, spread over all games | 830 | |
| Quiet among the searched | 368 | |
| Quiet slips with at least one deed | 83% (80% after move ten) | 50% |
| Claims the second program could not confirm | 0 of 1,949 | 0 |
| False sentences in the readings read by hand (50, then 30 others) | 0 after the changes below | 0 |
| One reading search on the iPhone 16 (release build) | 2.6 s in the middle, 2.8 s 95 of 100 | recorded only |

## What reading them changed

The first run had no claim the second program could refute, yet reading it showed sentences that misled. The
definitions and the second program changed together:

| It said | Where it misled | Now |
|---|---|---|
| It brings the queen out. | A recapture, or a piece escaping from deep in the other half | Only a piece leaving its starting square, without taking |
| It takes the d-file. | Any rook or queen move onto it, recaptures and checks included | Only a rook, to its back rank, without taking |
| It trades a bishop for a knight. | The second half of an exchange the other side began | Only an exchange the move begins |
| The king has little cover. | Pawns right beside it were not counted | Pawns beside it are cover |
| The top moves here are piece moves. | Only one move was good, and a pawn move stood third | "The best move here is a piece move" |
| White has more space. | Active pieces, with no pawn further forward | Also more pawns past the middle than the other side |
| It trades a queen for a queen. | Clumsy | It trades queens. |
| No pawn can ever attack it. | A pawn can change file by taking | No pawn can advance to attack it, and it is called an outpost |

At most one piece that is doing nothing is now mentioned beyond those the line uses; three in a row crowded out the
rest.

## What it still does not do well

- Where nothing is going on, a reading can be thin: a piece still at home and a half-open file.
- "It aims a piece at the squares beside the king" is true by its definition and often incidental.
- Most of the fixes were tuned on the first 50; the 30 others found one more (space), which is fixed.

It passes, so the reading gets its screens.
