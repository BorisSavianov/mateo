
## 13. The computer opponent

### Choosing a move

1. **One reply on both devices.** The device where you moved, or pressed Continue, asks for the reply. The random number for the draw is the first eight bytes of SHA-256 over the game's ID, a space and its log, as a whole number divided by 2^64. If both devices ever work out the same reply, they get the same move, apart from rare rounding differences.
2. **Chosen opening:** the next move of the line, as long as every move so far has followed it.
3. **Chances:** Maia-3's for every legal move. It gets the opponent's setting as the rating of both sides, and the last eight positions.
4. **Style:** see below.
5. **Far ahead** (five or more points of material): a move that stalemates you keeps a quarter of its chance (D-037), and a move that repeats a position for the third time keeps none. If nothing is left, step 5 is skipped.
6. **Draw:** the moves in alphabetical order, each with its share of the total.

A device that doesn't have the model named in a game uses the one it has. The label stays.

| Maia-3 setting | Stalemates, of games played out from five points ahead | People at that level |
|---|---|---|
| 800 | 6.9% | 6.3% |
| 1000 | 3.7% | 4.8% |
| 1200 | 3.2% | 4.6% |
| 1600 | 3.0% | 3.0% |

**Stockfish as the opponent** searches 3,000,000 positions, or as many as fit into a twentieth of its remaining time.

**A hint** shows the best move of a search of 300,000 positions.

**Pace** (not tested): `instant` replies at once. `natural` waits 0.7 seconds, plus up to 4.3 more if no single move stands out: 4.3 × (1 − the likeliest move's chance). It never uses more than a fortieth of its remaining time. The wait and the search run on the computer's clock.

### Styles

A style changes only moves with a chance of at least 3% and at least a tenth of the likeliest move's. Each chance is multiplied by e^points.

| Style | Points |
|---|---|
| Natural | 0 |
| Aggressive | +1 for a check. Plus a third of the change in attacks around the enemy king, limited to ±1. −0.5 for an even trade, or −1 if queens are traded. |
| Solid | +1 for an even trade. +1.5 for castling. Otherwise 0.7 for each pawn gained or lost in the king's cover. Plus a third of the drop in attacks around its own king, limited to ±1. |
| Tricky | For moves within 6 points of the best of these: a fifteenth of what it gains if you give the most natural reply, from 0 to 1. |

- **Attacks around a king:** how many times the other side's pieces and pawns attack its square and the squares next to it.
- **King's cover:** of the king's file and the files beside it, how many have an own pawn one or two squares in front of the king. It's 0 once the king leaves its first two ranks.
- **Even trade:** taking a protected piece, not a pawn, with a piece of the same value.
- **Tricky** asks Stockfish for the winning chance after each such move, and after Maia-3's likeliest reply to it, at 4,000 positions each.

| Style | Against natural at 1000 | At 1600 | What changed |
|---|---|---|---|
| Aggressive | +17 (−17 to +50) | +2 (−32 to +35) | 36 to 43% more checks |
| Solid | +9 (−25 to +42) | −2 (−35 to +31) | Over 50% more even trades, castles more often |
| Tricky | +44 (+4 to +85) | +57 (+19 to +97) | Stronger, so its label goes up by 50 |

Doubling the points for aggressive cost about 35 rating points and hardly changed the play.

### Draws and resigning

- **Your draw offer:** Stockfish looks at 150,000 positions. The computer accepts if its winning chance is at most 53 with twelve or fewer pieces on the board, kings and pawns included, or at most 40 at any time. It never accepts in the first ten moves. After a refusal, you can ask again five moves later. Refused offers aren't stored, so closing the game ends that wait. It never offers a draw itself.
- **Resigning, if switched on (D-036):** at least five points of material behind, with a winning chance of at most 3 at 150,000 positions, at four of its turns in a row. (Not tested.)

### Labels and your strength estimate

| Setting | 600 | 800 | 1000 | 1200 | 1400 | 1600 | 1800 | 2000 | 2200 |
|---|---|---|---|---|---|---|---|---|---|
| Base label | 600 | 750 | 925 | 1150 | 1250 | 1400 | 1550 | 1750 | 2050 |

- **Base label:** read from this table, between the points in a straight line. Tricky adds 50. The figures come from the [architecture](chess-architecture.md#ratings), and Phase 6 corrects them (Q-020).
- **From your choice to the setting:** take the label you chose, subtract the shift, and 50 for tricky, then read the table backwards. "About 1000" is setting 1067.
- **Counted games:** finished games against Maia-3 from the usual starting position, without a takeback in the log, with empty `aids`, and not deleted (A-003).
- **Estimate:** the puzzle rating's formula with its rule for breaks (section 16), starting at 1000 with a deviation of 350. Each counted game, in the order they ended, is one attempt against the base label, with a deviation of 100. A draw scores 0.5.
- **Shift (A-017):** if you've entered a Chess.com rapid rating and at least ten games count, all labels move by w × (your rating − estimate), where w = 150² ÷ (150² + deviation² + 75²). Otherwise the shift is 0.
- **Shown:** label = base label + shift, rounded to 50. Your strength = estimate + shift, give or take the deviation, from ten counted games on.

In a simulation, the range after ten games was ± 110 and right for seven players in ten. If all labels start 120 points off on average, entering your rating brings that down to about 85.

## 14. Labels and accuracy

Every move is compared with the best one, from the side of the player who made it. **Before** is the winning chance with the best move. **After** is the winning chance once the move is made. **Loss** is the difference, or 0 if the move was the engine's first choice. **Second** is the winning chance of the second-best move. **Found** is Maia-3's chance of the move at that player's level.

The first row that fits decides:

| Label | Rule |
|---|---|
| None | Only one legal move |
| Missed win | Before ≥ 75, loss ≥ 10, after ≥ 40, the opponent's last move lost ≥ 10, and after is at most 5 lower than the chance was before that move |
| Blunder | Loss ≥ 20 |
| Mistake | Loss ≥ 10 |
| Inaccuracy | Loss ≥ 5 |
| Opening | Every move of the game so far leads to a position in the opening list |
| Brilliant | A sound sacrifice, see below |
| Strong | The engine's first choice, second at least 10 lower, before > 10, second < 90, not a recapture, found < 1 in 3 |
| Best | The engine's first choice, second at least 5 lower |
| None | Everything else |

**Brilliant** needs all of these:

- The player wasn't in check, and the move is neither a promotion nor a recapture.
- It's the engine's first choice, or its loss is under 2. After ≥ 50.
- **Risk** of a move: the most the opponent can then win by taking a piece that isn't a pawn, minus what the move itself took. The exchange is counted with both sides free to stop. This move's risk is at least 2, and at least 2 higher than that of the least risky legal move. A negative risk counts as 0.
- Second < 90 and at least 5 lower than after.
- Found < 1 in 3.

| How often, for each player | At about 800 to 1200 on Chess.com |
|---|---|
| Inaccuracy, mistake, blunder | 2.9, 1.9 and 1.7 a game |
| Missed win | One in 3 games |
| Best | About 4 a game |
| Strong | One in 5 games |
| Brilliant | One in 46 games |

**The two passes:** labels, reasons, accuracy, the graph and the choice of key moments use the first pass only. The second pass gives each key moment its three lines, and has a say in two labels: Brilliant and Strong are shown only once their rules also hold with its scores. Until then, and if they don't, the move gets the next row that fits. In the test, the second pass agreed with 67 of 78 Brilliant and 45 of 52 Strong moves.

**Key moments:** every Brilliant, Strong and Missed win by either player, then the blunders and mistakes that lose most, twelve in all. If there are none of these, the three largest inaccuracies.

**Find a better move:** a move you try is right if it loses less than 5 points against the best, at 300,000 positions.

**Accuracy** follows Lichess:

1. One move scores 100 if its loss is 0. Otherwise `103.1668 × e^(−0.04354 × loss) − 3.1669 + 1`, kept between 0 and 100.
2. Take White's winning chance in every position. The starting position counts as +15 hundredths of a pawn.
3. The window is a tenth of the number of half-moves, rounded down, at least 2 and at most 8 positions. Each move has the window that ends with the position after it. The first moves share the first window.
4. A move's weight is the standard deviation of its window (divided by the count, not by one less), at least 0.5 and at most 12.
5. A player's accuracy is the average of two means of their moves' scores: the weighted mean, and the harmonic mean, in which scores below 1 count as 1.

It's hidden below ten moves for either side.

## 15. Reasons

Only slips get a reason, and only one that the board proves (D-015, D-034). The app compares two lines from the first pass: the move played with what follows it, and the best line.

1. **Mate:** the opponent now has a forced mate, or the player had one, and the stored line shows it to the end, at most six moves.
2. **Material:** count both lines at their last quiet point within ten half-moves. A point is quiet if no one is in check and no capture wins anything. If the best line ends at least one point better, that's the reason. If the played line ends below where it started, it says what's lost. Otherwise it says what was missed.
3. **Pattern:** look at the line of the side that wins the material, up to nine half-moves. The **deciding capture** is the first one after which that side stays at least one point ahead for the rest of the line. The first row that fits gives the name.

| Pattern | What must be true |
|---|---|
| Promotion | The winning side promotes a pawn in the line |
| **The deciding capture is its first move** | |
| Left unprotected | Nothing protects the piece taken |
| Taken by a cheaper piece | The piece taken is worth more than the piece that takes it |
| Attacked more often than protected | The exchange on that square wins at least one point |
| Its protector is pinned | A piece that seems to protect the square can't leave its line |
| **The deciding capture is its second move** | |
| Double check | The first move gives check with two pieces |
| Fork | The piece that moved attacks two or more targets and takes one of them next |
| Discovered check | The first move opens the line of a piece behind it, which gives check |
| Discovered attack | The first move opens the line of the bishop, rook or queen that takes next |
| Skewer | A piece worth at least as much stands in front, moves away, and the one behind it is taken by the same bishop, rook or queen |
| Protector removed | The first move takes a piece that protected the one lost next |
| Pin | The piece lost stood in front of something worth more, on the line of an enemy bishop, rook or queen |
| Trapped piece | Not a pawn. It's attacked, and every move it has loses at least two points. |
| Check wins time | The first move gives check, and the piece taken next is lost while the check is answered |
| Two threats at once | The first move also attacks a target other than the piece taken next |
| **Otherwise** | |
| None of these | "Loses a knight" or "Misses winning a rook", with the line |

A **target** is the king, something worth more than the attacker, or an unprotected piece. Pawns are never targets.

Each reason carries the squares and moves that prove it, which the board marks with 1, 2 and 3. A second program checks each proof in the tests.

| Slips at about 800 to 1200 | Some reason | A mate or a named pattern |
|---|---|---|
| Blunders | 74% | 43% |
| Mistakes | 46% | 16% |
| Inaccuracies | 40% | 12% |

## 16. Puzzles

### The app's own file

| Table | Columns |
|---|---|
| `puzzle` | `id`, `fen`, `moves`, `rating`, `deviation`, `daily` (its number in the daily list from 0, or null) |
| `theme`, `puzzle_theme` | Theme names, each marked as a pattern or not, and which puzzle has which |
| `opening` | Position, code and name, for the opening list |
| `info` | Version of the collection |

A later version of the app can add puzzles, but never removes or changes one, and never changes the daily list.

### Rating

Glicko-1. The app sorts all rated attempts by stamp and replays them.

- **Rated:** the first attempt at a Lichess puzzle, by stamp, in a session or as the daily puzzle. Attempts marked `again` or `own` never are.
- **Start:** the earliest `start` entry gives the rating, with a deviation of 350. Without one, it's 1200.
- **Break:** before each attempt except the first, deviation = √(deviation² + 46.2 × days since the last rated one), at most 350. Days are counted with fractions.
- **Attempt:** with q = ln 10 ÷ 400, puzzle rating p and puzzle deviation d:
  - g = 1 ÷ √(1 + 3q²d² ÷ π²)
  - E = 1 ÷ (1 + 10^(−g × (rating − p) ÷ 400))
  - D = 1 ÷ deviation² + q²g²E(1 − E)
  - new rating = rating + q ÷ D × g × (1 or 0 − E)
  - new deviation = √(1 ÷ D), at least 75
- The rating stays between 400 and 3000.

### Which puzzle comes next

- **Next ten:** drawn at random from the puzzles you haven't tried, 50 to 250 points below your rating, without those of the daily list. No two in a row share a pattern, such as a fork. If fewer than 50 are left, the range grows by 50 at both ends until there are enough.
- **Daily:** the file has a list of 2,000 puzzles rated 1000 to 1500 in a fixed order. Today's number is the days since 1 January 2027, by local date, divided by 2,000: the remainder counts, and it's never negative. It's rated like any other. A daily puzzle that's open at midnight stays until you leave it.
- **Missed:** a puzzle whose latest attempt failed is due once the local date is at least three days after that attempt's day. It leaves the pile once solved (A-006).
- **From your own games:** due at once, then the same rule.
- A due puzzle is skipped if it can't be found, or if its game is deleted.

### Puzzles from your own games

The review looks at the mistakes, blunders and missed wins of both sides. A position becomes a puzzle if the second-best move is at least 20 points worse than the best, and

- **a win was missed:** before ≥ 75 and after < 75, or
- **a save was missed:** before between 40 and 75, and after < 25.

About three in ten games give you one. In `puzzles`, each is `{"at": 41, "win": true, "moves": "e4f6 g7f6 d1g4"}`, where `at` is the half-move that slipped, counted along the current line. The line goes on while the best move stays 20 points ahead of the second, for at most three moves of yours. Positions that aren't in the game are searched at 300,000 positions.

Only the stored move is right, or any move that mates at once. That works because every other move is at least 20 points worse.

**After solving** any puzzle, you see the names of its patterns and the line. A sentence appears only where section 15 proves it.

## 17. PGN files

### Reading

| In the file | In the record |
|---|---|
| `White`, `Black`, `WhiteElo`, `BlackElo` | `white`, `black` |
| `UTCDate` and `UTCTime`, otherwise `Date` with `StartTime` or `Time` | `begun`. Unknown parts are left out: `2026-11`. A game without a date comes last in the list. |
| `FEN` | `start` |
| `TimeControl` | `clock` |
| Main line | `log` |
| `[%clk …]` | `left`, with tenths |
| All tags, in order | `pgn.tags`: `[["Event", "…"], …]` |
| The moves as the file writes them, if they come with comments, marks, scores or variations | `pgn.text`, letter for letter |

- **How it ended:** checkmate and the automatic draws come from the final position. Otherwise the app reads `Termination`. Chess.com writes a sentence there, such as "won by resignation". Lichess writes "Normal" or "Time forfeit". A win that is "Normal" but not mate is a resignation. A draw that fits no rule is by agreement. If nothing fits, the reason is `other`. With the result `*`, the log has no end.
- **Record ID:** the first of these that the file has.
  1. The tag `RecordId`, which this app writes: its value.
  2. An address on chess.com in `Link`: the first 32 hex digits of SHA-256 over `chess.com/live/<number>` or `chess.com/daily/<number>`.
  3. An address on lichess.org in `Site`: the same over `lichess.org/<8 characters>`. These are the first eight after `lichess.org/` or `lichess.org/game/`. Eight small letters are a page's name, not a game.
  4. Otherwise the same over seven lines: `FEN` or nothing, the moves separated by spaces, `White`, `Black`, the date, the time or nothing, and the result. Date and time are the tags that `begun` uses, as written.

  So the same game imported on both devices is one game.
- **Importing a game you have** changes nothing, unless the file has more moves. Then the longer log counts, with its `pgn`.
- **Deletion:** every import writes `del` as off with a new stamp. So it brings a deleted game back, also if this device didn't know that it had been deleted.
- **Which player is you:** if a name in the file is in your settings, that's you. If not, the app asks once for the whole file: "Which player are you?", with the names that appear most and "Neither". The answer becomes a `name:` entry.
- **Other kinds of chess:** a game whose `Variant` isn't Standard or From Position is left out, and the summary says so.

### Writing

- Only the current line is written, without takebacks. Clocks, variations, and the file's own tags and comments are included. If the game has a review, so are its scores, as `[%eval]`.
- Against the computer, the names are "You" and "Computer (about 1000)".
- `RecordId` is added, so that the app recognises the game when it comes back.

## 18. Limits and errors

| Limit | Value |
|---|---|
| One record | 700 KB. Apple's limit is 1 MB. |
| One imported file | 50 MB, 20,000 games |
| One imported game | 250 KB of text, 2,000 half-moves, 50 levels of variations. With 100 bytes for each half-move, kept free for a review, it has to fit into one record. In the test, reviews took up to 72. |

A game beyond these limits isn't added, and the import's summary says so. A change that would make a record too large isn't saved, and the app says that too.

| Problem | What you see |
|---|---|
| The device is full | The game goes on. A line says "Not saved. Your iPhone is full." |
| The database is damaged | The app sets the file aside and offers the last copy, or to fetch everything from iCloud |
| A record can't be read | It's left alone and counted in Settings. Everything else works. |
| iCloud is full | "Not syncing. Your iCloud storage is full." in Settings and the Mac sidebar |
