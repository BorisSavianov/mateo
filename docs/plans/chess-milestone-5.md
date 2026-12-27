# Milestone 5: your games. Progress

**Goal:** every game you've played, also on Chess.com, is easy to find and safe.

**Spec:** [roadmap](chess-roadmap.md#milestone-5-your-games), [design](chess-design.md), [data reference](chess-data-reference.md).

**Status: built and passing its tests on the Mac and in the simulator of the iPhone 17, not yet reachable from the app's own screens.** Written on 27 December 2026, on a branch that starts from `milestone-3`.

## Built

| Part | What it does |
|---|---|
| `PGN` | Reads and writes PGN, with the limits of the data reference. It keeps what it can of a damaged file and says what it couldn't read. |
| `GameReplay` | Shows any saved game, also one that played on after a draw by rule, which a game being played can't restore |
| `GameDatabase`, the library | The list with search, result, date and opening, read 200 games at a time. Recently Deleted, and emptying it after 30 days. "Which player are you?" and changing your side in one game. |
| `GameDatabase`, import and export | Takes in a file in groups of 100, recognises a game it already has, and can be stopped. Writes all games, or some, as one PGN file. |
| `Position` | A limit on the move counters, and a FEN that may be pasted without them |
| `SetupBoard` | A board to put pieces on |

**In the app:**

| Screen | What it does |
|---|---|
| Games | Your games by day, search and three filters, delete, export, your side, and Recently Deleted at the end. On the Mac the game stands beside the list. |
| A saved game | The board with both sides, the ruler, and on a wide Mac window the move list. Turn board, copy the position, analyse from here, export, delete. |
| Import and export | A file from the system's file window, progress with Stop, what happened, and "Which player are you?" |
| Recently Deleted | Days left for each game, and Restore |
| Analysis board | Set up a position, play both sides, step back and forward, copy and load a FEN, add to Games. It's there again when you come back. |

## Not built, or not finished

- **The tab bar and sidebar aren't part of this work.** `GamesScreen(app:)` and `AnalysisScreen(app:)` are what they show. Tests and pictures can open each alone, with `-screen games` or `-screen analysis`.
- **No advantage graph and no review** in the list or on a game. They're milestone 7.
- **No engine** on the analysis board. It's milestone 8.
- **One line only** on the analysis board: playing from an earlier move replaces what followed.
- **No real file from Chess.com or Lichess has been read.** The tests use files written the way those sites write them. Your own file, compared with another program's reading, is still to do.
- **Nothing has run on a real iPhone,** and nothing was measured there.

## Measured on the Mac

The database with 20,000 games of 20 half-moves, release build, on 27 December 2026. Other builds were running, at a load of 25 to 45, so a quiet Mac should do better. The screens' own drawing isn't included.

| What | Result | Needed |
|---|---|---|
| Opening the list, the first 200 games | 2 ms | 50 ms, 100 at worst |
| A search, the lines and then their number | 3 ms and 17 ms | 50 ms, 100 at worst |
| Filtering by result, date and opening | 1 ms | 50 ms, 100 at worst |
| Opening a game of 2,000 half-moves | 12 ms | |
| One step in that game | under 0.1 ms | 50 ms, 100 at worst |
| Importing 1,000 games | 0.3 s | 2 s, 5 at worst |
| Importing 20,000 games | 4.1 s | |
| "Which player are you?" for all 20,000 | 3.7 s, later 25 s | |
| Filling in 20,000 opening names, in the background | 5.1 s | |
| Exporting 20,000 games | 6.2 s | |
| Rebuilding the lists after an update | 3.4 to 6.2 s | seconds |

**Measured again after joining the rest of `milestone-3`,** with under 6 GB of the disk free: "Which player are you?" took 25 s twice, export 16 to 18 s and import 5 to 7 s. Why isn't known. The disk and the other builds may be the reason, or the added work on reviews and your own lines. Measure these again on a quiet Mac. Opening the list and searching were unchanged.

Every saved game finds its line in the search table by row number, and `ListPlanTests` asks SQLite how it will do it. By any other column, rebuilding 20,000 games takes many minutes.

To measure again: `MATEO_LIBRARY_GAMES=20000 swift test -c release --filter speedOfALargeLibrary` in `Modules`. Run it at normal priority or `taskpolicy -c utility`. With `taskpolicy -b` the disk is held back, and writing took 20 to 40 times as long.

## Tested on the screens

In the simulator of the iPhone 17, tests press the buttons of the test version: the empty list, an import with "Which player are you?", search and a filter, stepping through a game, a game that plays on after a draw by rule, delete and restore, choosing your side, setting up a position and adding it to Games, a position that can't be, pasting a FEN, and an export that is imported again through the system's file windows. They run Apple's accessibility check in light and dark and at the largest text.

The export and import test found that the iPhone greyed out every PGN file, also one the app had written, because iOS has no type for PGN. The app now declares it, as `com.apple.chess.pgn`, the name Apple's Chess uses.

On the Mac, pictures show the list, a saved game, Recently Deleted, the analysis board and setting up a position. The Mac screens weren't operated by hand or by a test, its file windows included, and no picture was taken at the smallest window.

Not tried: the smallest iPhone, a closed iPhone Duo, landscape, and VoiceOver by ear.

**One test depends on how busy the Mac is.** `savingIsFast` wants a save in under 5 ms. With several builds running at once it took 6 to 13 ms, with this milestone's change to saving and without it alike.

## Choices made while building

The documents leave these open. They stand unless you object.

- **"Won" in search means a game you won.** "White won" and "black won" ask for that result. So a search for "won" doesn't find a game you lost because the words say "Black won".
- **The opening filter goes by family,** the part of the name before the colon.
- **Stopping an import keeps the games already added,** and the summary says it stopped.
- **A game already held but unreadable by this version counts as known** and is left as it is.
- **Exporting from the list gives one file** named "Mateo games".
- **"Which player are you?" lists your games again 100 at a time,** so a move in a game you're playing doesn't wait for all of them.
