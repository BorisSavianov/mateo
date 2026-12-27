# Milestone 3: a whole game. Progress

**Goal:** you can play the computer from the first move to the result, and nothing you do loses the game.

**Spec:** [roadmap](chess-roadmap.md#milestone-3-a-whole-game), [architecture](chess-architecture.md), [data reference](chess-data-reference.md).

**Status: the app plays whole games on the Mac and in the iPhone simulator, and meets the measured limits on both devices.** The work was started on 26 December 2026, while a long iCloud measurement of milestone 2 was running. It's on the branch `milestone-3`, which holds everything from milestone 2 (finished on 27 December, D-058). You've played games on both devices.

## Built

| Part | What it does |
|---|---|
| `TimeControl` | The approved times, custom ones up to 3 hours and 60 seconds a move, and PGN's notation |
| `GameEvent` | Moves, takebacks and ends, written as in the data reference |
| `GameState` | One value for the whole game, with both clocks. It reads back from its saved form and refuses a damaged one. |
| `GameSession` | Turns, saving before the reply is asked for, pace, takebacks, resigning, leaving and coming back, time running out |
| `Maia` | Loads the converted Maia-3 and gives every legal move its chance |
| `ComputerOpponent` | Follows the chosen opening, applies the rule for when it's far ahead, and draws the move |
| `GameDatabase` | Your file, with the layout of the data reference: saving a game, unfinished games, "Start again", Recently Deleted, settings, a copy before a new layout, and what to do with a damaged file |
| `GameRecord`, `JSON` | A game as it's kept and synced, with its exact text and fingerprints |
| `Scripts/maia/` | Converts the published weights, and makes the test values from them |

**In the app:**

| Part | What it does |
|---|---|
| Play | The latest unfinished game on the board, with Continue, New game, and every other unfinished game. Each can be deleted. |
| New game | Strength from 600 to 2050 in steps of 50, your colour, and the time. The choices are kept for the next game. |
| The game | Clocks, the opening's name, looking back with the ruler, Take back, Resign, Start again, Finish later and the result. On the Mac also the move list, menus and typed moves. |
| Settings | Pace, haptics on the iPhone, and high contrast |
| `AppModel`, `GameModel` | Join the opponent, the game and the database. Leaving the app stops the clocks, saves, and gives back the opponent's memory. |
| `App/Collection.sqlite` | 3,865 opening names from Lichess's list, found by position. `Scripts/make-collection.py` makes the file and checks that the list is the recorded version. |

The free board of milestone 1 is in the test version only now, under "Board and checks".

## Measured on the Mac

| What | Result | Needed |
|---|---|---|
| Answers against the original weights, 150 positions | Same first choice in 149, largest difference 0.8 points in 100 | Close to the original |
| Games played to the end by the game session and the opponent | 1,000. python-chess found every move legal and every result right. | 1,000 |
| Won positions at setting 800 | 755 of 1,000 won, 72 stalemates | At least 680, at most 90 |
| Repeating a position for the third time while far ahead | Once, where it was the only legal move | Never by choice |

The 1,000 games were played at settings 600, 1000, 1600 and 2200, instantly and without takebacks. The won positions come from real Lichess games between players rated 1000 to 1280.

**The database,** tested on the Mac:

| What | Result | Needed |
|---|---|---|
| Closed by force while saving, 200 times | No saved move lost. Every file opened, and every log was a legal game. | 200 without loss |
| Saving a move, 600 times | 0.4 ms in the middle, 3.3 ms at worst | 5 ms, 20 at worst |
| Device full | The save fails, the game as last saved stays, and saving works again once there's room | The same |
| Damaged file | Reported, set aside without deleting anything. The last copy or a new file takes its place. | The same |
| A new layout that fails | The database is as it was, also the second time | The same |

A full device was imitated with a size limit on the file. A power cut was not tested.

## Tested on the screens

Tests press the buttons of the test version in the simulators of the iPhone 18 Pro and the iPhone 17e: a game to checkmate, a game left and continued, taking back, resigning, looking back, deleting, an opponent that fails, the times under Other, the real opponent, both ways up, the largest text, and Apple's accessibility check in light and dark. On the Mac, pictures of each screen, typed moves, the arrow keys and ⌘Z were checked.

In dark, Apple's check also reports words as too weak that a picture shows at more than 8 to 1. So its contrast complaints are passed over in dark, and `ContrastTests` measures every colour instead.

## Choices made while building

The documents leave these open. They stand unless you object.

- **The first move is free in every game,** as the data reference says for games between your devices. The clocks start after it, and it brings no increment.
- **The search is part of the natural pace.** If the wait is 2.9 seconds and the search takes 1, the reply comes after 2.9.
- **Sleep costs nobody time.** The timer stands still while the device sleeps.
- **A takeback on your turn takes back two half-moves,** and one while the computer is thinking. If the computer began, its first move can't be taken back.
- **A move from the chosen opening comes after 0.7 seconds,** the shortest natural wait.
- **If the computer gives no legal move,** the game says so and can ask again.

- **A saved game only ever gets longer.** The database refuses a log that doesn't begin with the saved one.
- **After a failed update the copy becomes the database again,** and the next try makes a new copy. Otherwise a second failure could bring back an older state.

- **Play again and Start again use the same choices,** with the same colour. "Either" is drawn only on the New game screen.
- **A game without a move isn't kept,** so leaving one at once leaves nothing behind.
- **On the Mac, New game and Play change only the column beside the board.** The board stays where it is.
- **The arrow keys work in the window, not as menu shortcuts.** As shortcuts they'd be taken from Settings too.
- **The Mac's sidebar is the one that was drawn,** not Apple's own.
- **The About page lists the five largest parts that come from others.** The AGPL and CC0 are linked, not shown in full.
- **New Game and Take Back are never dimmed in the Mac's menus.** Dimmed, their shortcuts stayed dead until the menu was opened. With nothing to do, they do nothing.
- **Take Back while looking back only returns to the game,** so a move you can't see is never taken back.
- **"A close game for you" appears on New game from ten counted games on,** as a button under the ruler.

**Still open:** search as the data reference describes it also finds lost games under "won", because their words include "Black won". This matters when search is built.

## Built at the same time

Other sessions build parts of later milestones on their own branches, cut from this one: reading and writing PGN files (5), move labels and accuracy (7), the puzzle rating (9), and the reasons for moves (8). All four are merged into this branch and have their screens.

## Measured on the Mac

| What | Result | Limit |
|---|---|---|
| Start until the first screen | 0.29 to 0.34 s, five starts | 0.6 s |
| First screen | 107 MB at most | 150 MB |
| Playing with Maia-3 | 161 MB at most | 200 MB |
| Pieces sliding | 1.0 and 2.6 ms late per second, 17% of one core | 10 ms, 25% |
| A piece being dragged | None late, 12% | 10 ms, 25% |
| A button shows its reaction | 33 ms | 100 ms |
| Running clock | 0.2% | 2% |
| Running clock with tenths | 1.3% | 5% |

- **The tenths cost about twice as much at first,** because every new digit made the whole strip measure itself again. The clock now keeps its room, and only the digits change ten times a second.
- **The longest pause while a piece slid** was 83 milliseconds in one run and 47 in the other. The limit for not responding is 100.

## Measured on the iPhone

On your iPhone 16 with iOS 27.4, connected by cable, on 27 December 2026.

| What | Result | Limit |
|---|---|---|
| Start until the first screen | 0.09 to 0.15 s, six starts | 0.6 s |
| First screen | 54 to 76 MB | 150 MB |
| Playing with Maia-3 | 119 MB | 200 MB |
| Pieces sliding | 0.7 ms late per second, 18% of one core | 10 ms, 25% |
| A piece being dragged | None late, 10% | 10 ms, 25% |
| A button shows its reaction | 37 ms | 100 ms |
| Board open, nothing happening | 0.1% | 1% |

Sliding misses its target of 15%, but stays within the limit.

## Not done yet

- **Not measured on the iPhone:** the running clock, battery and heat

**Done since:** the messages for a full device, a damaged file, a full device at the start and a newer version have screen tests. Leaving the app, the game is saved after at most 4 ms. Coming back, both engines are ready in 0.16 s on the iPhone and 0.14 s on the Mac, at worst 0.38 and 0.47.

**Found by those tests:** if a backup brought back only the main file of the database, the app waited forever at the start. Now it opens it.

**Your check passed on 27 December 2026:** a game works on the Mac and on the iPhone, with leaving, continuing, a call and a locked phone. The computer's natural pace feels right to you, so it stays as it is. You didn't mention haptics or the screen staying on.

**Found by the PGN work:** the game session can't restore some imported games, such as one played past a third repetition. It doesn't have to: imported games open for looking, for a review or on the analysis board. `Position(fen:)` now refuses move counters above 100,000, which used to crash later.

## From milestone 2

- **Leaving the app with the engines open:** the memory remedy works on the iPhone. 153 MB stays, against a target of 200 MB, so nothing has to change.
- **Sync:** the database has the columns for it, but receiving, merging and emptying belong to milestone 6.
