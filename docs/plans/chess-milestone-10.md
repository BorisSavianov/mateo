# Milestone 10: progress. The calculations

**Goal:** a quiet look at how you're doing, and a fair opponent with one press.

**Spec:** [roadmap](chess-roadmap.md#milestone-10-progress), [data reference](chess-data-reference.md), sections 4, 13 and 16, [performance](chess-performance.md).

**Status: everything below the screen is built and tested on the Mac. The Progress screen isn't.** The work was done on 27 December 2026 on the branch `feat/milestone-10-progress-12be58`, cut from `milestone-3`. Nothing ran on an iPhone.

## Built

| Part | Module | What it does |
|---|---|---|
| `StrengthEstimate` | Training | Your strength from counted games as a range, how many games are missing before ten, the shift of all labels, and the suggested opponent |
| `ProgressFigures` | Training | Everything the screen shows, as plain values: puzzle rating, its curve, results by theme, days practised, strength |
| `PracticeMonth` | Training | One month's days of practice, for the calendar |
| `ComputerOpponent.baseLabel`, `label`, `setting`, `strengths` | Engines | The base label of a setting and style, and labels, settings and the ruler's stops with a shift |
| `progressRows`, `strengthRows` | Storage | What the figures need, read in one go: attempts, starting ratings, counted games, entered ratings |
| `listDay`, `rebuildDays` | Storage | Fill the table `entry` from the day records |
| `PuzzlePatterns` | Storage | The patterns of thousands of puzzles at once, from the app's own file |

No result is stored. The table `entry` holds only what the day records say, and it can be rebuilt from them.

## Results

**Compared with a separate calculation:** `Scripts/make-progress-reference.py` makes six histories as raw records and works out every figure from the documents, not from the app's code. The app reads the same records through its database. All figures are the same: estimate, deviation, shift, range, suggestion, every label and setting, puzzle rating, curve, themes, days and months. Two databases that got the records in different orders and in two halves also agree.

**1,000 simulated players, ten games each, three times:** their labels are off by 120 points on average, and each opponent by another 100 or so, as in Phase 5.

| How the player picks opponents | True strength inside the range | Widest range, each way | Labels off, then corrected |
|---|---|---|---|
| Near their own strength, as in Phase 5 | 684, 697, 690 | 120, 115, 115 | 116 to 121, then 85 to 86 |
| From 1000, up after a win and down after a loss | 696, 707, 703 | 115, 115, 115 | 118 to 124, then 84 to 87 |
| Always 1000, whatever happens | 748, 733, 742 | **145**, 145, 145 | 118 to 124, then 85 to 90 |
| Needed | 650 | 120 | |

**The limit of 120 points isn't met for someone who always plays the same opponent, far from their own strength.** Such games say less. Long breaks widen the range too: 14 games about two months apart gave 152 points. The app shows the honest range in these cases.

**Speed,** with 60,000 attempts from a collection of 150,000 puzzles and 20,000 counted games:

| What | Processor's time, held back, two runs | Estimated at normal speed |
|---|---|---|
| Everything the screen needs, the middle of seven | 387 and 458 ms | 150 to 185 ms |
| Of that, reading the rows | 107 and 109 ms | about 45 ms |
| Of that, the patterns of all puzzles tried | 181 and 247 ms | 70 to 100 ms |
| Listing all 5,000 day records again | 2.3 and 2.6 s | about 1 s |

**The limit of 0.3 seconds isn't proven yet.** The Mac was busy with other work, so every test ran with `taskpolicy -b`, which keeps it on the slow cores. The same queries took about 2.5 times as long there, hence the estimate. It would meet the limit but miss the target of 0.1 seconds. The test applies the real limit in an ordinary run, and 0.75 seconds when it's held back. To check it on a quiet Mac: `cd Modules && swift test -c release --filter SpeedTests`.

The history is large on purpose: 60,000 attempts are 12 a day for almost 14 years.

**Damaged and half-synced records:** entries without a usable time, kind, puzzle or answer are left out, and those beside them still count. An impossible puzzle rating makes an attempt unrated, but its day counts as practice. A game without a side, a known result or a move doesn't count. Impossible times no longer close the app: the puzzle rating's subtraction overflowed before.

**All modules' tests:** 465 of 468 passed in one full run, in a release build held back in the same way. Three older speed tests failed. They measure time on the clock, and up to a hundred processes were waiting for the Mac's ten cores.

| Test | In the full run | Alone, still held back |
|---|---|---|
| `savingIsFast` (Storage) | failed | passed, 4.4 ms in the middle |
| `takesWellUnderATenthOfASecond` (Review) | failed | failed, 309 ms at most against 100 |
| `aLargeFileIsReadInTime` (ChessCore) | failed | failed, 11.2 s against 5 |

This branch changes nothing in Review or ChessCore. Both tests need another run on a quiet Mac.

## Choices made while building

The documents leave these open. They stand unless you object.

**Strength**

- **The range is shown in tens,** such as 890 to 1110, and moves with the shift.
- **Before ten games there's no suggested opponent,** because an estimate from three games jumps by more than 100 points. New game keeps its own default until then.
- **The suggestion is the offered rating nearest to your strength,** the higher one if two are equally near. It's never Stockfish. It's a label, so it holds for every style.
- **Two games that ended in the same millisecond** are ordered by their IDs, so both devices agree.
- **A game without a usable time still counts.** It comes first, and no break is counted from it.
- **An entered rating counts from 100 to 3500.** Anything else is passed over, and the entry before it counts.
- **Only Chess.com's rapid rating moves the labels.** Other pools and sites aren't listed.

**Labels**

- **The ruler moves with the shift:** it offers every round rating that an opponent really plays at. With a shift of 100 it runs from 700 to 2150.
- **Finished games keep the label they began with.**
- **If the labels move, your chosen strength goes to the nearest one offered.**

**Screen**

- **Figures that aren't there yet show what they need,** such as how many games are missing. Themes appear from five puzzles on.
- **"A close game for you" is a button under the ruler.** It never chooses by itself.
- **Settings beyond the table** count as its nearest end.

**Puzzles**

- **The curve has one point for each day with a rated puzzle:** the rating after that day's last one.
- **Results by theme count only rated attempts,** so the first try at each puzzle. Returned puzzles and those from your own games are left out, because you had seen them, or they have no theme.
- **A theme appears after five puzzles.** One alone would show 0% or 100%. The most frequent come first.
- **Only patterns are themes,** not words like "short" or "endgame".
- **Every attempt makes its day a day of practice,** also a returned puzzle or one from your own games.

**Code**

- **The table of base labels stays in Engines, and Training gets finished base labels.** No module may import the other, and a second table could drift apart from the first.
- **Dates are worked out without Apple's calendar,** which took 98 of 139 milliseconds. A test compares every day from 1869 to 2100.

## What the screen needs to know

1. **Join the modules in the app.** `Modules/Tests/ProgressTests/Join.swift` does it and can be copied. Then:

   ```swift
   let rows = try await database.progressRows()
   let patterns = try puzzlePatterns.patterns(of: rows.attempts.map(\.puzzle))
   let figures = ProgressFigures(rows, patterns: patterns)
   ```

   Do this away from the main thread. For New game, `StrengthEstimate(try await database.strengthRows())` is enough.
2. **List day records when they change.** Whatever writes or receives one has to call `GameDatabase.listDay(json, db)` in the same transaction. In milestone 6's `store(_:_:unsent:_:old:)` that's one line before `guard kind == 1`: `if kind == 2 { try Self.listDay(json, db) }`. Without it, new attempts appear only after the lists are rebuilt.
3. **New game:** take the ruler's stops from `ComputerOpponent.strengths(shift:)` and the setting from `setting(forLabel:style:shift:)`. A kept choice can lie outside the stops after the shift changes, so limit it to the first and last. `suggestedOpponent(among:)` takes the same stops.
4. **Strength:** show `range` with "about", or `missingGames` while it's nil. `rating` is for a review's level, not for the screen.
5. **Themes** have the collection's names, such as `backRankMate`. The words come from the app.
6. **Months:** `practice(inMonthOf:)` gives each day of the month and the weekday of the first, counted as `Calendar` does.
7. **An empty screen:** `puzzleRating` is nil before the first rated puzzle, `themes` is empty until one has five.

## Found on the way

- **Rebuilding the games list takes quadratic time.** `GameDatabase.list` deletes from the table `search` by `id`, which has no index there, so each game searches the whole table. In a separate test, 1,000 games took 0.1 seconds, 2,000 took 0.4, 4,000 took 1.3 and 8,000 took 6.3. With 20,000 games the app's own rebuild hadn't finished after about nine minutes, at low priority on a busy Mac. The performance document expects 3.1 seconds. The same line runs with every saved move and every received game. Not changed here, because milestone 5 works on that code.

## Wishes for other documents

- **Data reference, section 13:** say that the suggestion waits for ten games, and that the ruler's stops move with the shift.
- **Data reference, section 16:** say which attempts count for a theme, and from how many puzzles on it's shown.
- **Roadmap and specification, milestone 10:** say that the 120 points hold for opponents near your strength.

## Not done

- **The speed at normal priority,** on the Mac and on an iPhone. Nothing ran on an iPhone at all.
- **Your check:** do the figures match what you remember, and is the suggested opponent fair?
