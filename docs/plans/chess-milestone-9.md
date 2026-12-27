# Milestone 9: puzzles. Progress

**Goal:** practice that is never far too easy or too hard.

**Spec:** [roadmap](chess-roadmap.md#milestone-9-puzzles), [data reference](chess-data-reference.md) section 16, D-059.

**Status: everything is built, and the app has its 150,000 puzzles.** Your check is open, so the milestone isn't finished.

## Built

| Part | What it does |
|---|---|
| `Training` | The rating, the choice of the next puzzle, sessions of ten, today's puzzle and the return of missed ones |
| `PuzzleCollection` | Reads the collection from the app's own file, and finds puzzles by rating and theme |
| Puzzles | The next ten, today's puzzle, those from your own games, and missed ones |
| The puzzle | The board, the rating moving along its ruler, the theme once it's solved |

## The collection

`Scripts/make-collection.py` made it from Lichess's file of 1 December 2026, which you approved (D-061).

| What | Result |
|---|---|
| Source | `lichess_db_puzzle.csv.zst`, 311,006,374 bytes, SHA-256 `5ca83388981ff2f480ebc2e18f532bef820ec89312ec0583cd5c19a9d52ef12a` |
| Puzzles | 150,000, rated 399 to 2975, about equally many in each band from 600 to 2600 |
| Size in the app | 25.5 MB with the opening names. The plan said about 29 MB for the puzzles alone. |
| Solutions | All 150,000 played through with the app's own rules, none wrong |
| Daily puzzles | 2,000 rated 1000 to 1500, none with a pattern of the one before |
| Finding the next ten | At most 0.05 s on the Mac, at every rating from 400 to 3000. The limit is 0.2 s. |

These checks run with the other tests, in Debug with every fiftieth puzzle.

With 3,000 puzzles behind you, the next ten are there in 0.08 s on the iPhone and on the Mac, at worst 0.09.

## Choices made while building

The documents leave these open. They stand unless you object.

- **The first time, you choose a starting rating** from 400 to 2000 in steps of 50. It suggests 1000. Puzzles from your own games don't ask, because they don't count for the rating.
- **A wrong move goes back and you can try again.** The attempt counts as missed, once.
- **A puzzle solved after a miss says "That's it".**
- **Today's puzzle can be done once.**
- **The ten that were chosen stay** until you try one of them. After a session, "Ten more" chooses new ones.
- **Without the collection,** only your own games and missed puzzles are listed.
- **⌘1 to ⌘4 from a game keep it for later,** as Finish later does.

## Not done yet

- **Your check:** a session of ten on the iPhone, today's puzzle on the Mac, and the same rating on both afterwards
