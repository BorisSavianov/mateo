# Chess app: data reference

Status: written on 2026-12-26 for Phase 5. This is the exact version of the [data design](chess-data-design.md), for whoever builds the app. If the two disagree, this file counts. Nothing here authorizes code.

"Tested" means the rule ran in a throwaway simulation or on real games. The figures are in the [research notes](chess-research-notes.md#phase-5-data-and-systems-design). IDs such as D-035 refer to the [decision log](chess-decision-log.md).

1. [Conventions](#1-conventions)
2. [Records](#2-records)
3. [Game record](#3-game-record)
4. [Day record](#4-day-record)
5. [Settings record](#5-settings-record)
6. [Local database](#6-local-database)
7. [iCloud](#7-icloud)
8. [Merging](#8-merging)
9. [Sending, receiving, emptying](#9-sending-receiving-emptying)
10. [New versions of the app](#10-new-versions-of-the-app)
11. [Messages between the Mac and the iPhone](#11-messages-between-the-mac-and-the-iphone)
12. [How a game ends](#12-how-a-game-ends)
13. [The computer opponent](#13-the-computer-opponent)
14. [Labels and accuracy](#14-labels-and-accuracy)
15. [Reasons](#15-reasons)
16. [Puzzles](#16-puzzles)
17. [PGN files](#17-pgn-files)
18. [Limits and errors](#18-limits-and-errors)
19. [Examples and test values](#19-examples-and-test-values)

## 1. Conventions

- **Format:** records and messages are JSON in UTF-8. Numbers are whole unless stated.
- **Unknown keys are kept** wherever they appear, and written back unchanged. This is what lets two app versions share a record.
- **Half-move:** one move by one side. "Event" means one entry in a game's log.
- **Stamp:** `[milliseconds since 1970, device ID]`. A new stamp is the larger of the device's clock and the last stamp it has given or seen plus one. Stamps are ordered by time, then by device ID. `[0, ""]` is older than any change.
- **Device ID:** eight random characters from a to z and 2 to 7. It's kept in the database and in the Keychain, marked "this device only". If the two differ when the app starts, the database came from another device's backup, and the app makes a new ID.
- **Fingerprint:** the first 16 hex digits, in lower case, of SHA-256 over the value's JSON text. That text is written in one exact way:
  - no spaces, and the keys of every object sorted by their UTF-8 bytes
  - whole numbers only, a missing key stays missing, and null is written as `null`
  - in strings, only `"`, `\` and the control characters below U+0020 are escaped: as `\b`, `\t`, `\n`, `\f` and `\r`, the others as `\u001f`. Never `/`, and nothing outside ASCII.

  Apple's JSONEncoder doesn't promise this form, so the app has its own small writer. The definition can never change, because fingerprints are compared between app versions. Section 19 has test values.
- **Record IDs:** 32 hex digits in lower case. They are random for games started in the app. Section 8 covers second versions and section 17 imported games.
- **Piece values:** pawn 1, knight 3, bishop 3, rook 5, queen 9.
- **Winning chance** of the side to move, from 0 to 100, for a score in hundredths of a pawn: `50 + 50 × (2 ÷ (1 + e^(−0.00368208 × score)) − 1)`. Scores beyond ten pawns count as ten. A forced mate counts as 100 or 0, a finished draw as 50.

## 2. Records

Everything that syncs is one of three kinds of record. A record looks the same in the local database and in iCloud.

| Kind | Name | How many |
|---|---|---|
| Game, with its review | `game-<record ID>` | One for each game |
| Day | `day-<device ID>-<yyyymmdd>` | One for each device and day with a puzzle or a rating entry |
| Settings | `settings` | One |

Every record starts with `v`, the lowest format an app must know to read and change it safely. Version 1.0 writes 1 everywhere.

A **table of entries** appears in all three kinds. It's an object whose values are `[value, stamp]`. Changing or removing an entry writes a new value with a new stamp. An entry is never dropped, or an older copy could bring it back.

## 3. Game record

| Key | Value |
|---|---|
| `v`, `id` | Format and record ID |
| `of` | The ID of the first version, if this is a second version of a game. Otherwise null. |
| `kind` | `computer`, `devices`, `import`, or `board` for a game added from the analysis board |
| `begun` | Local date and time with its offset. For imports, as much as the file gives, such as `2026-11-03` or `2026-11`, or null. |
| `start` | FEN of the starting position, or null for the usual one |
| `white`, `black` | The players, see below |
| `clock` | Time control in PGN's notation, such as `600+5`, or null |
| `log` | The events, see below |
| `left` | For each event, the milliseconds left on the clock of the side that made it, with the increment. Null for takebacks, for the end, and without a clock. |
| `now` | `[White, Black]`, both clocks at the last save, or null |
| `aids` | For each hint, the number of events in the log when it was shown, in ascending order |
| `played` | Stamp of the last change to `log`, `left`, `now` or `aids` |
| `pgn` | What an imported file says beyond this, or absent (section 17) |
| `notes` | Table of entries: your changes |
| `review` | The review, or absent |
| `del` | `{"on": false, "at": [0, ""], "seen": null}` |

- `kind`, `begun`, `start`, `white`, `black` and `clock` never change once the game exists.
- A game is saved from its first move. Until then it isn't a record, and if it ends without a move, nothing is kept.
- **From the analysis board:** its first line becomes the log and its other lines become notes. "Add to Games" asks for the two names and the result, all optional.
- **Imported games and games from the board count as finished** from the start. If no result is known, the log has no end, and a longer import of the same game goes on with it.

### Players

| Player | Value |
|---|---|
| Computer | `{"engine": "maia3-23m-1", "setting": 1067, "label": 1000, "style": "natural", "opening": "e2e4 e7e5 g1f3", "pace": "natural"}` |
| Stockfish | `{"engine": "stockfish-19"}` |
| Your other device | `{"device": "mac"}` or `{"device": "iphone"}` |
| Someone in an imported game | `{"name": "…", "rating": 1043}` |
| You, against the computer | `{}` |

`opening` is the line you chose, as moves, or null. `label` is the rating shown when the game began.

### The log

Events are separated by spaces, in the order they happened. Nothing is ever taken out.

| Event | Written as |
|---|---|
| Move | From-square, to-square and promotion: `e2e4`, `e7e8q`. Castling is the king's move: `e1g1`. |
| Takeback | `<2` or `<1`, the number of half-moves taken back |
| End | Result and reason: `1-0:resignation`. Always last. |

- Results are `1-0`, `0-1` and `1/2-1/2`.
- Reasons are `checkmate`, `resignation`, `time`, `stalemate`, `repetition`, `fifty`, `material`, `time-material`, `agreement` and `other`.
- A move that ends the game by rule and its end are added in the same save, by whichever device adds the move.
- The current line is what remains after applying the takebacks.
- A takeback also puts both clocks back to where they were at that position.
- A log with an end gets no more events. Playing on from one of its positions starts a new game.
- **Start again** marks the unfinished game as deleted and starts a new one with the same choices. The old one waits in Recently Deleted.

### Notes

A **place** names a position by the moves that lead to it: the first 12 hex digits of SHA-256 over those moves, separated by spaces. The starting position is `0`.

| Entry | Value |
|---|---|
| `you` | `w`, `b` or `-`: which side was you, or neither |
| `l:<place>` | A move in a variation: `{"m": "g1f3", "from": "<place before it>", "n": 1}`. Removed: the same with `"off": true`. |

- **`you`** is set from the start against the computer, with the stamp `[0, ""]`. Otherwise it's absent until you choose in the game's menu. Until then, the app compares the names in an imported game with yours (section 5). If neither fits, the list shows "White won" instead of "You won".
- `n` is the move's position among those that branch off at the same place. If two are equal, the one with the earlier stamp comes first, then the one with the smaller `m`.
- Variations from an imported file stay in `pgn`. Notes only hold what you add, and an entry with `off` for each imported move you remove.
- Removing a line marks each of its moves. If one of those moves still has a living move after it, it's shown again, because your other device was still working there.

### Review

A review covers the current line. "Position 0" is the start, "position 5" comes after the fifth half-move.

| Key | Value |
|---|---|
| `moves` | Fingerprint of `log` |
| `engine`, `net` | `stockfish-19` and the start of the network's fingerprint |
| `size` | Positions searched in the first and second pass: `[300000, 3000000]` |
| `maia`, `level` | Model, and the rating used for White's and Black's moves |
| `scores` | For every position, the best and second-best score: `[41, 20]`. They're from White's side, in hundredths of a pawn or as `"#3"` and `"#-3"`. The second is null if there's only one legal move. The whole entry is null if the game is over by rule there. |
| `lines` | For every position, the best line, or null as above. Up to twelve half-moves for the positions before and after a slip, up to six elsewhere. |
| `found` | For every move: Maia-3's chance of the move played and of the best move, in thousandths |
| `key` | For each key moment, by its half-move: up to three lines of up to twelve half-moves, with their scores: `{"6": [{"s": -27, "l": "g7g6 h5f3"}]}` |
| `puzzles` | Puzzles found in this game, for both sides (section 16) |

The first pass fills `scores`, `lines` and `found` in order. The second pass fills `key`, in the order of the moves. How far a review has come shows in the number of entries. Labels, reasons, accuracy and the choice of key moments aren't stored. The app works them out from these figures.

**`level`** is on Lichess's scale for blitz games, because Maia-3 learned from those. For the computer it's the setting, for Stockfish 2600. Other ratings are read from this table, between the points and on beyond them in a straight line, and kept between 600 and 2600:

| Rating | | | | | |
|---|---|---|---|---|---|
| Chess.com rapid | 800 | 1000 | 1200 | 1500 | 1800 |
| Chess.com blitz | 485 | 710 | 935 | 1295 | 1690 |
| Lichess rapid | 1280 | 1430 | 1580 | 1790 | 2015 |
| **`level`** | **1080** | **1230** | **1380** | **1620** | **1880** |

- A Lichess blitz rating is used as it is.
- A game counts as blitz if its first time plus 40 increments is under ten minutes on Chess.com, or under eight on Lichess. Everything longer, daily games and games without a clock count as rapid.
- The app takes the first of these it has: the rating in the imported file, the Chess.com rating you entered, its own estimate (on Chess.com's rapid scale), the other player's rating, 1230.

### An emptied game

Thirty days after a deletion, the record shrinks to `{"v": 1, "id": …, "of": …, "gone": true, "del": …}` and stays that way.

## 4. Day record

`{"v": 1, "device": "k7q2m4xa", "day": "2026-12-26", "e": {…}}`, where `e` is a table of entries. Each entry has a random 12-digit hex ID and never changes. The day is the device's local date when the entry is written.

| Entry | Value |
|---|---|
| Puzzle attempt | `{"t": "try", "p": "0aBcD", "r": 1104, "rd": 77, "ok": true, "wrong": null, "ms": 31000, "how": "session"}` |
| Puzzle rating chosen | `{"t": "start", "r": 1000}` |
| Your Chess.com rating | `{"t": "rating", "site": "chess.com", "pool": "rapid", "r": 1050}` |

- `p` is the Lichess puzzle ID, or `<record ID>:<half-move>` for a puzzle from your own game.
- `r` and `rd` are the puzzle's rating and deviation at that moment.
- **An attempt is written once,** at the first wrong move, when the solution is shown, or when the puzzle is solved, whichever comes first. `ms` is the time until then. Further tries in the same sitting write nothing. Neither does leaving a puzzle without a wrong move.
- `ok` means that every move was right. If it's false, `wrong` is the first wrong move, or null if the solution was shown.
- `how` is `session`, `daily`, `again` or `own`.
- Only the earliest `start` counts. The app asks for it before your first puzzle, and not if any `start` or attempt exists already.
- A `rating` with `"r": null` means that you cleared the field.
- Days with at least one attempt are the days you practised.

## 5. Settings record

`{"v": 1, "e": {…}}`, a table of entries.

| Entry | Values | Default |
|---|---|---|
| `resigns` | Whether the computer may resign (D-036) | false |
| `pace` | `natural` or `instant` (A-008) | `natural` |
| `new` | The choices on the New game screen, as one value: `{"strength": 1000, "style": "natural", "side": null, "clock": "600+0", "opening": null}` | As shown |
| `name:<site>:<name>` | true if this name is you in imported games, false if no longer | none |

- `strength` is the label you chose, or `"stockfish"`. `side` null means random, `opening` null means any.
- `<site>` is `chess.com`, `lichess.org` or `other`. Names are compared without regard to upper and lower case.
- When a name changes, the app works out again which side was you in the imported games with that name.

**Kept on each device instead:** sound, haptics, high contrast, iCloud on or off, the chess clock's times, and the analysis board you left open. These depend on the device in your hand.

**The iCloud switch** is on by default in builds that have iCloud. Turning it off stops Apple's engine and keeps its state. Changes are still marked as unsent. Turning it on again first checks the account (section 7).

## 6. Local database

Two SQLite files, both read through GRDB. Yours holds the tables below. The app's own is read-only (section 16).

```sql
@@SCHEMA@@
```

- A change writes the record, its worked-out rows and `state.stamp` in one transaction.
- `library`, `own`, `entry` and `search` can be rebuilt from `record` at any time. That happens when `state.derived` doesn't match the app.
- `record.gone` is set to the device's own clock when a game arrives or is saved with a deletion whose `del.at` is new to this device. It's cleared when `del.on` is false.
- `state.link` holds the game that's open between your devices, the invitation it came from, and the refused invitations (section 11).
- `library.finished` is 1 if the log has an end, and for imported games and games from the board. `counted` says whether the game counts toward your strength estimate (section 13).
- `library.graph` is the small advantage graph: one byte for each position, 0 to 100.
- `own` lists only puzzles for the side that was you.
- `search.words` holds the players' names, the opening's name and code, the event, the site, and the words for the result: "won", "lost" or "drew" if a side was you, and "White won", "Black won" or "draw".
- The file uses write-ahead logging with `synchronous=NORMAL`: a crash loses nothing, a power cut can lose the last move.
- It keeps Apple's default protection, so sync can work while the iPhone is locked. Before the first unlock after a restart the file can't be opened. The app waits, and never takes this for a damaged or empty database.

## 7. iCloud

| Item | Value |
|---|---|
| Database | Private |
| Zone | `chess` |
| Record type | `Item`, the only one |
| Fields | `v`, a plain number, and `body`, encrypted data |
| Record names | As in section 2 |

- `body` must be encrypted from the first deployment. Apple doesn't allow it to be added later.
- One generic type means that later versions need no change to the permanent layout.
- **What stays readable:** Apple can see record names, sizes and dates. The names contain random numbers, a device ID, the dates of puzzle days, and for imported games a fingerprint. So they show on which days and how many devices you practised. Someone who has them could also check whether a particular public game was imported.
- A batch holds at most 200 records and 1.5 MB. Apple's documents give different limits, and its engine doesn't split a batch that's too big.
- Order of sending: settings, unfinished games, days, then finished games from the newest.

| What Apple reports | What the app does |
|---|---|
| Records fetched | Merges each one (section 9) and saves them |
| New sync state | Saves it when it comes, which is after the changes it covers. If saving a fetched record failed, it saves no later state, stops the engine and starts it again from the last saved state. |
| A single record deleted | Keeps its own and clears `apple`. The app never deletes records in iCloud. |
| Record changed on the server | Merges with the version enclosed in the error, then sends again if needed |
| Unknown record on sending | Clears `apple` and sends it again |
| Missing zone on sending | Creates the zone if this device has never seen it. Otherwise as in the next row. |
| Zone deleted, data purged or encryption reset | Stops syncing, keeps everything and offers "Upload again" |
| iCloud storage full | Keeps the records unsent, says so in Settings, tries again at the next start or when you ask |
| Batch too large | Halves it |
| Signed out | Stops syncing, keeps everything (A-015) |
| Another account | Stops and asks: add these games to this account, or keep them on this device only |
| No network, busy servers | Nothing. Apple's engine tries again by itself. |
| Any other error | Keeps the record unsent, notes the error, and shows "Not syncing" if it lasts a day |

`state.account` remembers the account by the user ID that iCloud gives this app. The app syncs only while the account signed in is that one. "Add" sets it to the new account and uploads everything again. "Keep on this device only" turns the iCloud switch off.
