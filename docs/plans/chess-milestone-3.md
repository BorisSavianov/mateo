# Milestone 3: a whole game. Progress

**Goal:** you can play the computer from the first move to the result, and nothing you do loses the game.

**Spec:** [roadmap](chess-roadmap.md#milestone-3-a-whole-game), [architecture](chess-architecture.md), [data reference](chess-data-reference.md).

**Status: the game logic, the opponent and the database exist as tested code.** The work was started on 26 December 2026, while a long iCloud measurement of milestone 2 was running. It's on the branch `milestone-3`, cut from `milestone-2`, which isn't accepted yet. Nothing here is on a screen, and the app doesn't use it yet.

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

The app doesn't connect these parts yet.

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

**Still open:** search as the data reference describes it also finds lost games under "won", because their words include "Black won". This matters when search is built.

## Built at the same time

Other sessions build parts of later milestones on their own branches, cut from this one: reading and writing PGN files (5), move labels and accuracy (7), the puzzle rating (9), and the reasons for moves (8). The labels, the accuracy and the puzzle rating are merged into this branch. The others aren't yet.

## Not started

- Maia-3 inside the app, and its speed, memory and answers on the iPhone
- The database inside the app: its folder, the device's ID in the Keychain, and the messages for a full device and a damaged file
- The list of opening names
- All screens, and Settings
- Every measurement and your check

## Waits for milestone 2

- **Leaving the app with the engines open:** the memory remedy works on the iPhone, but you haven't decided on its limits yet.
- **Sync:** the database has the columns for it, but receiving, merging and emptying belong to milestone 6.
