
## Phase 5: data and systems design

Gathered on 2026-12-26: three research agents, and Claude's own measurements on real games and in simulations. Four reviewers then checked the two data documents. Confidence is marked as above.

### Labels and reasons

- Chess.com's bands for the winning chance a move loses, out of 100: inaccuracy 5 to 10, mistake 10 to 20, blunder 20 or more. They depend on the player's rating, in a way it doesn't publish. ([source](https://support.chess.com/en/articles/8572705-how-are-moves-classified-what-is-a-blunder-or-brilliant-and-etc); medium confidence, read through a search tool because the site refuses automatic requests)
- Lichess uses 5, 10 and 15 on the same scale. ([source](https://raw.githubusercontent.com/lichess-org/lila/master/modules/tree/src/main/Advice.scala); high confidence)
- Chesskit and En Croissant, two open-source apps, use 5, 10 and 20. ([Chesskit](https://raw.githubusercontent.com/GuillaumeSD/Chesskit/main/src/lib/engine/helpers/moveClassification.ts), [En Croissant](https://raw.githubusercontent.com/franciscoBSalgueiro/en-croissant/master/src/utils/score.ts); high confidence)
- Nobody publishes numbers for Miss, Great or Brilliant on Chess.com. Open tools ask for a sacrifice, a good position afterwards and no easy alternative. (same sources; high confidence)
- A study predicted which moves people had marked as brilliant with 79% accuracy, partly from how unlikely the move looked to Maia. ([source](https://arxiv.org/html/2406.11895v1); high confidence)
- Lichess's puzzle maker calls a position a puzzle if the best move is 35 points better than the second. ([source](https://raw.githubusercontent.com/ornicar/lichess-puzzler/master/generator/generator.py); high confidence)
- Its rules for themes describe a relation on the board, such as a pin or an exposed king. They don't prove that it wins anything. ([source](https://raw.githubusercontent.com/ornicar/lichess-puzzler/master/tagger/cook.py); high confidence)

### Puzzles

- Practice with gaps beats practice in one go (g = 0.74). Growing gaps are no better than equal ones (g = 0.034). (Latimier and others 2021, [ERIC](https://api.ies.ed.gov/eric/?search=title%3A%28meta-analytic+review+spacing+retrieval+practice%29+AND+Latimier&format=json); high confidence, studies of facts and concepts, not chess)
- Lichess drops a missed puzzle after one correct repeat and doesn't schedule repeats. ([source](https://github.com/lichess-org/lila/blob/master/modules/puzzle/src/main/PuzzleReplay.scala#L65); high confidence)
- Its daily puzzle is picked from those rated 2150 to 2300. ([source](https://github.com/lichess-org/lila/blob/master/modules/puzzle/src/main/DailyPuzzle.scala#L38); high confidence)
- No study was found on repeating the same chess position. (medium confidence)

### How games end

- FIDE: positions are the same if the same side is to move and all possible moves are the same, including castling rights and en passant captures. Running out of time is a draw if the opponent can't mate by any series of legal moves. ([source](https://handbook.fide.com/chapter/E012023), articles 9.2.3 and 6.9; high confidence)
- Lichess tests a time-out by material. python-chess uses the same test. ([Lichess](https://github.com/lichess-org/scalachess/blob/master/core/src/main/scala/InsufficientMatingMaterial.scala#L35), [python-chess](https://github.com/niklasf/python-chess/blob/master/chess/__init__.py#L2537); high confidence)
- lichess-bot offers and accepts draws only at ten or fewer pieces with ten level scores in a row, and doesn't resign by default. ([source](https://github.com/lichess-bot-devs/lichess-bot/blob/master/config.yml.default#L32); high confidence)
- PGN has no word for resignation, repetition or stalemate. Chess.com writes a sentence such as "won by resignation", Lichess writes "Normal". ([PGN](http://www.saremba.de/chessgml/standards/pgn/pgn-complete.htm), [Lichess](https://github.com/lichess-org/lila/blob/master/modules/game/src/main/PgnDump.scala); high confidence, Chess.com's from two public files only)

### iCloud and the database

- An encrypted field must be encrypted from the start. ([source](https://developer.apple.com/documentation/cloudkit/encrypting-user-data); checked)
- Apple's documents name different limits for one batch: 200, 250 and 400 records, and 2 MB. CKSyncEngine doesn't split a batch that's too large. (SDK 27.3 headers; checked)
- Apple doesn't promise an order for fetched changes. It asks apps to save its sync state together with the data. (same source; checked)
- Apple's documents disagree about encryption resets: one says to delete the local data, another to upload it again. ([one](https://developer.apple.com/documentation/cloudkit/encrypting-user-data), the other in the SDK's headers; checked)
- Nothing found says how long Apple remembers deletions for a device that stays offline. The design doesn't depend on it, because the app never deletes records in iCloud. (medium confidence)
- Copying a database file that's in use can damage the copy. SQLite's `VACUUM INTO` makes a safe one. ([source](https://www.sqlite.org/howtocorrupt.html); high confidence)
- GRDB can tell whether a database was changed by a newer app. The app has to ask before it updates anything. ([source](https://github.com/groue/GRDB.swift/blob/master/GRDB/Migration/DatabaseMigrator.swift); high confidence, read, not run)

### Measured on real games

The games come from the first 60 MB of [Lichess's file for November 2026](https://database.lichess.org/): rated games, without bots. Ratings are converted with ChessGoals' table: Chess.com rapid 800, 1000, 1200, 1500 and 1800 is about 1280, 1430, 1580, 1790 and 2015 in Lichess rapid, and about 1080, 1230, 1380, 1620 and 1880 in Lichess blitz. Maia-3 learned from blitz games, so it needs the second row.

| Question | Sample | Result |
|---|---|---|
| How do games end? | 4,000 rapid games each at about 800 to 1000 and 1000 to 1200 on Chess.com | Resignation 56 and 57%, mate 31 and 29%, time 10 and 11%, repetition 1.1 and 1.7%, stalemate 1.1 and 0.8% |
| How often does a side five pawns ahead win? | The same games | 84 and 86% |
| Stalemate among games played out from there | The same games | 4.8 and 4.6%. Below 800: 6.3%. |
| What does a side three pawns ahead score? | 6,112 games with Stockfish scores | 63% at 800 to 1000, 68% at 1000 to 1200. Lichess's formula says 75%. |
| Labels with limits 5, 10, 20 | 120 rapid games at 800 to 1200, Stockfish at 400,000 positions | For each player and game: 2.9 inaccuracies, 2.1 mistakes, 1.9 blunders. With 15 as the last limit: 2.9, 1.3, 2.7. |
| Does the new limit need a bigger search? | 385 moves from Phase 4's test, 300,000 positions against 3 million | No. 95.8% get the same label, as before. |
| Labels in the app's order, with Missed win first | The same 120 games | 2.9 inaccuracies, 1.9 mistakes, 1.7 blunders, Missed win one in 3 games, Best about 4 a game |
| Praise labels | The same 120 games; Brilliant on 1,529 games | Strong one in 4.6 games, Brilliant one in 39. A search of 3 million positions agrees with 45 of 52 and 67 of 78 of them. That leaves one in 5.3 and one in 46. |
| Which slips can be explained? | 1,660 slips from the 120 games | A mate or material: 74% of blunders, 46% of mistakes, 40% of inaccuracies. A mate or a named pattern: 43, 16 and 12%. |
| Do "exposed king" and "weak pawn" explain the rest? | The same games | They fire on 17 and 16% of the other mistakes, but also on 7 and 10% of good moves |
| Puzzles from your own games | The same games | 28% of sides get at least one |
| Draw offers | 1,039 real offers, Stockfish at 150,000 positions | The rule accepts 21%, people accepted 9%. It accepts all 120 positions that were late and level. |
| When do people resign? | 829 and more games that ended by resignation | Middle value: a winning chance of 2 to 3 in 100 |

### Measured with the computer opponent

| Test | Result |
|---|---|
| Stalemate chance times 0.25 when five or more points ahead, 700 positions for each setting | Stalemates in played-out games: 6.9% at 800, 3.7% at 1000, 3.2% at 1200, 3.0% at 1600. Won: 73, 79, 86, 84%. |
| The same without the rule | 13.1, 10.7, 7.9, 6.2% |
| Styles against natural, 300 to 400 games each at 1000 and 1600 | Aggressive +17 (−17 to +50) and +2 (−32 to +35). Solid +9 (−25 to +42) and −2 (−35 to +31). Tricky +44 (+4 to +85) and +57 (+19 to +97). |
| What the styles change, for 100 moves | Aggressive: 16.2 checks instead of 11.9 at 1000, 14.3 instead of 10.0 at 1600. Solid: 4.6 even trades instead of 3.0, and 5.0 instead of 3.2. |
| Twice the effect | Aggressive −35 (−67 to −3). Solid +10. |
| Missed puzzles, simulated for a year at ten new ones a day | 4.2 a day come back if one solution is enough, 8.8 with two, 12.7 with three |
| Strength estimate, 4,000 simulated players | After ten counted games: ± 110, right for 69 to 72 in 100. An average label error of 120 falls to about 84 with your Chess.com rating. |

### Simulated sync and device link

These figures are from the final rules. The four reviewers had found faults in earlier ones, for example that deleted games never left iCloud, and that a withdrawn invitation could still start a game after a restart.

| Simulation | Size | Wrong at the end |
|---|---|---|
| Sync, two devices | 18,000 histories, 585,000 changes, 47,000 deletions, 14,700 second versions | 0 |
| Sync, three devices | 18,000 histories, 586,000 changes, 42,000 deletions, 19,700 second versions | 2: a game that had been brought back was deleted again |
| Device link | 200,000 games, 1,285,000 broken connections, 799,000 restarts | 1: a clock ran 26 seconds before the break was noticed |
| Which game is open | 9,000 evenings of invitations, games put off, breaks and restarts, 43,900 games | 0 |

To see whether the simulations notice mistakes, Claude broke the rules on purpose, one at a time:

| Broken sync rule | Wrong histories, of 1,500 with two devices | With three |
|---|---|---|
| The last save wins | 1,461 | 1,476 |
| Only Apple's list knows what's unsent | 1,116 | 1,072 |
| Removed variations leave no trace | 652 | 542 |
| A deletion always wins | 651 | 684 |
| Emptied games are refused by iCloud's version | 460 | 365 |
| Apple's sync state saved before the data | 295 | 386 |
| A takeback shortens the game | 241 | 218 |
| Keys that only one version has are dropped | 90 | 117 |
| Whichever review comes last stays | 78 | 85 |
| A day replaced as a whole | 69 | 34 |
| Records really deleted in iCloud | 58 | 65 |
| Stamps from the plain clock | 48 | 49 |
| An older app drops what it doesn't know | 47 | 52 |
| Thirty days counted from the stamp of the deletion | 25 | 12 |
| Hints only from the longer game | 12 | 5 |
| An older app reads what it can't understand | 11 | 18 |
| A received version replaces ours without merging | 5 | 11 |
| A change during sending is forgotten | 2 | 9 |
| Second versions get a random number | 0 | 24 |
| Second versions get a number from all their moves | 0 of 9,000 | 33 of 9,000 |
| An undone deletion keeps its old time | 8 of 9,000 | 6 of 9,000 |
| A held record stays after a readable one arrived | 0 of 9,000 | 2 of 9,000 |
| Emptied before the deletion was sent | 1 of 9,000 | 1 of 9,000 |

| Broken rule for the device link | Wrong games, of 5,000 |
|---|---|
| The Mac measures both clocks | 4,138 |
| No comparison after a break | 2,684 |
| Clocks run on while the devices are apart | 456 |
| A longer game on the iPhone is refused | 121 |
| The Mac answers before saving | 21 |
| The iPhone sends before saving | 20 |
| Draw offers carry no number | 20 |
| The time after the last move always counts | 18 |
| Moves carry no number | 17 |
| Draw offers survive a break | 9 |
| After equal games, the Mac's figure for the iPhone's clock counts | 8 |
| The Mac calls time for the iPhone | 3 |
| A resignation is dropped after a break | 1 |
| Messages from an old connection still count | 6 of 60,000 |
| The board stays open while apart | 1 of 60,000 |
| A missing event is ignored until the lengths are compared | 0 of 60,000, harmless |

| Broken rule for invitations | Wrong evenings, of 9,000 |
|---|---|
| The invitation isn't named again after a break | 3,188 |
| The open game isn't sent again | 2,089 |
| Withdrawn invitations aren't remembered | 726 |
| A game that was left can be reopened by an old answer | 473 |
| The open game is forgotten at a restart | 314 |
| A late acceptance counts | 180 |
| The iPhone creates games too | 67 |
| Withdrawn invitations are forgotten at a restart | 11 |
| Invitations survive a break | 0, harmless |

| Database on the Mac, ordinary SQLite | 5,000 games, 15,000 attempts | 20,000 games, 60,000 attempts |
|---|---|---|
| File | 45 MB | 182 MB |
| First 50 games of the list | 0.2 ms | 0.2 ms |
| Search | 0.1 to 0.4 ms | 0.4 to 0.5 ms |
| A game with its review | 0.03 ms | 0.04 ms |
| All puzzle attempts | 30 ms | 138 ms |
| Saving a move | 0.3 ms, slowest 42 ms | 0.2 ms, slowest 6 ms |
| Safety copy | 2.1 s | 2.1 s |
| Rebuilding the lists, in Python | 2.3 s | 2.6 s |

A game takes 1.1 KB, or 6.6 KB with its review. The largest took 14.8 KB. The Mac was busy with other work during this test.

**Corrected during this phase:** Claude's first index of the real games misread 1.5% of them. Everything above was counted again with the corrected one.

### Pairing by code

- The app follows the scheme behind Bluetooth's comparison of six digits: one side commits to its random number before it sees the other's. That's what stops someone in between from trying numbers until the digits match. ([source](https://arxiv.org/abs/2006.16921); checked. The app's own version is untested.)
- Bluetooth's digits cover only one coordinate of each public key, which has been criticised. The app covers the whole key. (medium confidence for the criticism, read in search results only)

**Not settled:**

- Nothing has run in the real iCloud, on the iPhone or between two devices. GRDB hasn't been run either. Sync and the device link were simulated separately, never at the same time.
- Which fields iCloud sends when an older app saves a record. The design avoids the question with a single field.
- What Apple's sync does when your iCloud storage is full, and how long its change history lasts.
- How the rule for resigning feels, and whether you notice the styles.
- Whether the labels suit games from Chess.com as well as they suit games from Lichess.
