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
create table record (          -- the original of everything that syncs
  name   text primary key,     -- game-…, day-…, settings
  kind   integer not null,     -- 1 game, 2 day, 3 settings
  body   blob,                 -- the record; null if only a newer version is held
  unsent integer not null,     -- 1 while iCloud doesn't have this version
  edit   integer not null,     -- goes up with every change
  gone   real,                 -- when this device first saw the game's present deletion, or null; never sent
  apple  blob,                 -- Apple's part of the iCloud record, kept only while needed
  held   blob                  -- a newer version that this app can't read yet
);
create index record_unsent on record(kind) where unsent = 1;
create index record_gone on record(gone) where gone is not null;

create table state (           -- this device only
  key    text primary key,     -- device, stamp, account, sync, derived, link, and section 5's local settings
  value  blob
);

create table library (         -- worked out from the game records, without emptied ones
  id text primary key, of text, kind integer, begun text, played real, ended real, finished integer,
  deleted real, result integer, how integer, white text, black text, you integer,
  setting integer, style text, label integer, counted integer, moves integer, opening text,
  accuracyWhite real, accuracyBlack real, graph blob
);
create index library_list on library(finished, begun desc) where deleted is null;
create index library_counted on library(ended) where counted = 1 and deleted is null;

create table own (             -- worked out from the reviews: puzzles from your own games
  id text primary key, game text, at integer, win integer, fen text, moves text, begun text
);
create index own_game on own(game);

create table entry (           -- worked out from the day records
  id text primary key, kind integer, at real, device text, day text,
  puzzle text, rating integer, deviation integer, solved integer, wrong text, ms integer, how integer
);
create index entry_puzzle on entry(puzzle, at) where kind = 1;
create index entry_at on entry(kind, at, device);

create virtual table search using fts5(id unindexed, words);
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

## 8. Merging

These rules are tested. They look only at the two versions in front of them. No memory of an earlier shared version is needed.

```text
latest(a, b)                    two tables of entries
  every entry of either. Where both have one, the later stamp wins.
  Equal stamps: the value whose JSON text (section 1) is larger.

seen(game)                      what a deletion remembers of a game
  fingerprint of the record without v, id, of, kind, left, now, played, review, del

better(a, b)                    two reviews of the same moves
  the one with the higher engine version, then the larger size (second pass first),
  then more entries in scores and key together, then the larger fingerprint

merge(mine, theirs)             theirs is the version from iCloud
  settings and days:
    result = theirs, plus any key that only mine has
    v = the higher of the two
    e = latest(mine.e, theirs.e)
  games: join(mine, theirs)

join(mine, theirs)
  if one or both are gone:
    both: the one with the later del.at
    one:  the gone one stays if living.del.at is not later than gone.del.at
          and seen(living) = gone.del.seen. Otherwise the living one stays.
  if neither log starts with the whole of the other:
    result = theirs, exactly as it is
    second = a copy of mine, but
      of = mine.of, or mine.id if that is null
      id = first 32 hex digits of SHA-256 over mine.id, a space, and mine's events
           up to and including the first that differs, separated by spaces
  otherwise:
    result = theirs, plus any key that only mine has
    v = the higher of the two
    log, left, now, played, pgn = from the longer log
      Same log: from the version with the later played.
    aids = the numbers in either
    review = of the reviews made from exactly these moves, the better one, or none
    notes = latest(mine.notes, theirs.notes)
    del = deletion(mine, theirs, result)

deletion(mine, theirs, game)
  both on:   on, at = the later one, seen = seen(game)
  both off:  the one with the later at
  one on:    if its at is earlier than the other's at: the other's (brought back later)
             if its seen = seen(game): it stays on
             otherwise: the other's, exactly as it was
```

- Logs are compared event by event, not letter by letter.
- **Placing a second version:** if a game with that ID already exists, the result is join(the new second version, the existing game). If that gives yet another version, it's placed the same way.
- A second version that's new or has changed is saved with `unsent = 1`, in the same transaction as the merge.
- It's shown as "Second version" only while the game in `of` is in the list.

## 9. Sending, receiving, emptying

**Changing something**

1. Save the record with `unsent = 1` and `edit + 1`.
2. Tell Apple's engine that the record has changed. For an unfinished game: at the end, when you leave the app, or a minute after the first unsent change. For a running review: when it ends or you leave it. For everything else: at once. When you leave the iPhone app, it also asks iOS for background time and calls `sendChanges` (A-028, not tested).
3. When the app starts, tell the engine about every record with `unsent = 1`. Apple's own list may have missed the last ones.

**Sending**

1. Take the record as it is now and remember its `edit`.
2. If it's saved: keep `apple`, and clear `unsent` only if `edit` hasn't changed since.
3. If iCloud has another version: receive that version as below, then send again if the record is still unsent.
4. When `unsent` is 0, clear `apple`. Keep it for the settings, for today's day record and for unfinished games. Without it, the next save is simply refused once and merged.

**Receiving** a record, whether fetched or enclosed in an error. All of it is one transaction.

1. Raise the device's last stamp to the highest one in the record. Keep the record's Apple part in `apple`.
2. If `v` is higher than this app knows: put the record in `held`, change nothing else, and don't send it. Otherwise clear `held`.
3. If we don't have the record: keep it as it is, with `unsent = 0`.
4. If ours has nothing unsent and theirs is gone: take theirs.
5. Otherwise merge. `unsent` is 1 exactly if the result's fingerprint differs from that of theirs.
6. Clear `apple` as in step 4 of sending. Update the worked-out rows, and tell an open board or review.

An open board moves on to the longer log and says "Continued on your iPhone". If there is a second version, the board keeps the one you were playing on.

**Upload again:** create the zone if it's missing, clear every `apple`, set every `unsent` to 1, forget Apple's sync state and start its engine anew.

**Emptying:** when the app starts and once a day, a game is emptied if `del.on` is true, `record.gone` is more than 30 days ago, nothing about it is unsent and no newer version is held. With iCloud off, it doesn't matter whether it's unsent. Emptying is a change like any other, so it's sent.

- Each device counts from when it first saw the deletion, by its own clock. So it doesn't matter if the two clocks differ. Only a clock that jumps ahead by weeks in the meantime empties a game early. One that was ahead at the deletion and is put right later empties it late.
- The first device to finish its thirty days empties the game for both.

## 10. New versions of the app

- **The database** changes in numbered steps, each in its own transaction.
  1. If it contains a step this app doesn't know, it was opened by a newer version. The app changes nothing and says so.
  2. Before the first new step, the app makes a complete copy: it deletes a leftover temporary copy, lets SQLite's `VACUUM INTO` write a new one, and then renames it after the version it came from. A finished copy is never overwritten. If this fails, for example because the device is full, no step runs, nothing has changed and the app says so.
  3. The steps run. If one fails, the app closes the database, deletes its `-wal` and `-shm` files, puts the copy back, stops and says so.
  4. The copy stays until the next update.
- **Records** get a higher `v` only when an older app would misread or damage them. New optional keys don't need it.
- **A held record** is shown as one line in Games: "1 game needs the newer version of this app."
- **After an update**, everything in `held` is received again (section 9).
- **Tests keep** a database, a set of records and a recorded device link from every released version.

## 11. Messages between the Mac and the iPhone

Each message is a length (four bytes, the highest first) and a JSON object, at most 256 KB. Unknown kinds and keys are ignored. The connection is described in the [architecture](chess-architecture.md#mac-against-iphone). The iPhone announces itself and the Mac connects (D-055).

| `k` | From | Other keys | Meaning |
|---|---|---|---|
| `hello` | Both | `link`, `lowest`, `device` | First message: the newest and oldest link version this side can speak, and its device ID. The highest one both know is used. |
| `refuse` | Both | `why`: `update-me` or `update-you` | No link version in common |
| `mine` | iPhone | `game` | After every new connection: its latest game with the Mac, the whole record, or null |
| `game` | Mac | `game`, `open`, `inv` | The official game without `notes` and `review`, or null; whether it's open; the invitation it came from |
| `invite` | Both | `inv`, and `side`, `clock`, `start`, or `game` | An invitation, with its number. To a new game, or with the record of an unfinished one to go on with. |
| `withdraw` | Both | `inv` | Taken back |
| `no` | Both | `inv` or `offer` | Invitation or draw offer declined |
| `yes` | iPhone | `inv`, `game` | Invitation accepted. If it was to an unfinished game, `game` is the iPhone's version of it, or null. |
| `yes` | Both | `offer` | Draw offer accepted |
| `made` | iPhone | `id`, `n`, `e`, `left` | Its player's move, resignation or lost time |
| `played` | Mac | `id`, `n`, `e`, `left` | An official event |
| `offer` | Both | `id`, `offer`, `n` | Draw offer, with its number |
| `ping` | Both | `id`, `n` | Sign of life, every two seconds. Without an open game, `id` is null and `n` is 0. |
| `leave` | Both | `id` | Finish later |
| `pair` | Both | `step`, `data` | Pairing with a code only, see below |

`n` is an event's place in the log, starting at 0. In `offer` and `ping` it's the length of the sender's log. `left` is the clock of the player who made the event. For an end it goes into `now`. An end by rule isn't sent, because both devices add it with the move.

The rules below are tested unless marked.

### Moves

1. The Mac's log is the official one. The iPhone's may be ahead by its player's last move, and a resignation after it.
2. Each device saves an event before sending it.
3. When the Mac gets `made`:
   - `n` is the length of its log, it's that player's turn and the rules allow the event: it adds the event and answers with `played`.
   - A resignation while the game is on, with `n` no larger than that length: the same.
   - `n` is larger: an event is missing. It ends the connection, connects again and compares.
   - Anything else: it answers with the whole `game`.
4. When the iPhone gets `played`:
   - The next event: it's added.
   - The event it already has at that place: that's the confirmation.
   - Another event in place of its last one: the Mac's came first. Its own is dropped, except that a resignation is sent again if the game is still on.
5. Nothing heard for six seconds, or a different `n` in three pings in a row: the connection counts as lost.
6. When the connection is lost, a running clock stops and is saved, the board closes, and open offers and invitations lapse. Messages from an earlier connection are ignored.

### After every new connection

The iPhone sends `mine`. The Mac compares the two logs, saves the result and answers with `game`. Only then does the board open and the clock run. If `game` doesn't arrive within six seconds, the iPhone closes the connection and the Mac connects again.

| The iPhone's log | The Mac's log becomes | The clocks |
|---|---|---|
| The same | As it is | Each player's clock from their own device |
| Longer | The iPhone's. This also repairs a Mac that lost its last move in a power cut. | The iPhone player's from `mine.now`. The Mac player's from `left` of their last move among the added ones, if there is one. |
| Shorter | As it is | The Mac's figures |
| Different | As it is. If the iPhone's ends with a resignation and the game is still on, that's added. | The Mac's figures. With a resignation, the iPhone player's from `mine.now`. |

The iPhone replaces the keys it gets in `game`. It keeps its own `notes` and `del`, and its review if that still fits the log.

### Clocks

7. Each device keeps the clock of the player holding it and reports it with every event. The clock runs from the moment the other side's move is on screen. Only that device can call time for its player.
8. White's first move is free: the clocks start once it's made, and it brings no increment.
9. When the game ends, the device that ends it counts its own player's running time. A clock running on the other device stops, and the time since the last move isn't counted.

### Draw offers

10. An offer counts only if `n` matches when it arrives. It stands until the other player moves or answers. The Mac records the agreement. If both have offered, it's a draw.

### Which game is open

11. Each device saves which game is open between them and the invitation it came from. It also saves the numbers of the invitations it has withdrawn and of those whose game it has left.
12. On `mine`, the Mac adds the iPhone's game if it doesn't have it. It answers with the game that's open, or if none is, with the iPhone's game as not open, or with null.
13. The iPhone shows exactly that. But if it has withdrawn that invitation or left that game, it answers `leave`.
14. So a game reopens by itself after a lost connection or a restart, and never after Finish later.
15. **Finish later** closes the game at once. `leave` is sent if there's a connection. Otherwise rules 12 and 13 settle it at the next one. A game without a move is thrown away.
16. Both players may invite. The first invitation to be accepted counts. An invitation ends when it's answered or withdrawn, when a game begins, or when the connection is lost. One that arrives while a game is open is ignored, and so is a `yes` to one that no longer stands.
17. Only the Mac creates and opens games. If an unfinished game turns out to be finished on one device, both get it as finished and not open.

### iCloud during the game

18. While the two are connected, the iPhone marks the game as unsent, but tells Apple's engine only when the connection or the game ends. (Not tested.)

If both devices make an event just as the connection breaks, and both send the game to iCloud before they meet again, the merge keeps a second version nobody needs. It can be deleted.

### Pairing

Each device has a P-256 key pair. The private half stays in its own Keychain. The public half is a Keychain item that syncs, so your own devices learn it through iCloud Keychain. A device accepts a connection only from a public key it got this way, or by a code. If the other device's key, or the device itself, hasn't appeared after a minute, a device uploads its own key again (D-057).

**With a code,** if the other device's key hasn't arrived, for example because iCloud Keychain is off (not tested):

1. Both players choose "Pair with a code". For two minutes, each device also trusts an unknown key on the connection between them. It carries nothing but `pair`.
2. Step 1, the iPhone: `data` is SHA-256 over the text `chess-commit-1`, the iPhone's public key, the Mac's public key and 32 random bytes it keeps to itself for now.
3. Step 2, the Mac: 32 random bytes of its own.
4. Step 3, the iPhone: its random bytes. The Mac checks them against step 1.
5. Both show six digits: the first eight bytes of SHA-256 over the text `chess-code-1`, the iPhone's key, the Mac's key, the iPhone's random bytes and the Mac's, as a whole number modulo 1,000,000, with leading zeros.
6. The players compare them, and each confirms on their own device. Step 4, both: "confirmed". A key is trusted only once both have confirmed, and it's saved on this device only.

A failed check, a "No" or the end of the two minutes throws everything away. Public keys are taken from this very TLS connection, in the 65-byte form. `data` is written as hex digits. Someone between the two devices has to choose their numbers before seeing the players', so one attempt fools them with a chance of one in a million. Bluetooth's comparison of numbers works like this too ([source](https://arxiv.org/abs/2006.16921)).

## 12. How a game ends

| End | Rule |
|---|---|
| Checkmate, stalemate | No legal move, in check or not |
| Repetition | The same position for the third time (D-032). It's the same if the pieces, the side to move and the castling rights match. An en passant square counts only if the capture is legal. |
| Fifty moves | 100 half-moves without a capture or a pawn move, unless the last one is checkmate |
| Not enough material | King against king, king and one knight or bishop against king, or only bishops that all stand on squares of one colour |
| Time | Lost, unless the opponent couldn't mate with any play. Then it's a draw, `time-material`. The test is python-chess's `has_insufficient_material`, which Lichess matches. |
| Agreement, resignation | By the players |

The same rules decide games between your devices, against the computer and on the analysis board. An imported game keeps the result in its file.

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

**Best lines** on the analysis board, in variations and between key moments are the three best of a search of 1,000,000 positions. They aren't stored. (A-036)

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

- **Base label:** read from this table, between the points in a straight line. Tricky adds 50. The figures come from the [architecture](chess-architecture.md#ratings), and the match in Phase 6 showed that they need no correction.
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

**The two passes:** labels, reasons for slips, accuracy, the graph and the choice of key moments use the first pass only. The second pass gives each key moment its three lines, and has a say in two labels: Brilliant and Strong are shown only once their rules also hold with its scores. Until then, and if they don't, the move gets the next row that fits. In the test, the second pass agreed with 67 of 78 Brilliant and 45 of 52 Strong moves.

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

A reason appears only if the board proves it (D-015, D-034). For a slip, the app compares two lines from the first pass: the move played with what follows it, and the best line.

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

**Good moves (A-041):** Brilliant and Strong moves get a reason too. The app compares two lines from the second pass: the one that begins with the move, and the best of the others.

1. **Mate:** the move forces mate in at most six moves, or the other line allows one in at most six.
2. **Material:** both lines need a quiet point, as above. If the move's line ends at least one point better, that's the reason. If it ends above where it started, it says what's won. Otherwise it says what's saved.
3. **Pattern:** the same table, for what's won.

"Best" moves have only their pin. In the test, 40 of 67 Brilliant and 27 of 41 Strong moves got a reason, and 20 of those 67 reasons had a named pattern.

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

## 19. Examples and test values

A program made these examples with the rules above, Stockfish 19 and Maia-3. Line breaks are only for reading.

**A game against the computer, with its review.** White gives up the queen, takes that back and mates. The sixth half-move of the current line, `g8f6`, allows mate in one: it loses 51.6 points and is the only key moment. `d1h5` loses 5.2, an inaccuracy. The two notes are a variation you added: `g7g6` and `h5f3` instead.

```json
{
  "v": 1,
  "id": "50d858e0985ecc7f60418aaf0cc5ab58",
  "of": null,
  "kind": "computer",
  "begun": "2027-01-05T19:42:10+02:00",
  "start": null,
  "white": {},
  "black": {"engine": "maia3-23m-1", "setting": 1067, "label": 1000, "style": "natural", "opening": null, "pace": "natural"},
  "clock": "600+0",
  "log": "e2e4 e7e5 d1h5 b8c6 h5f7 e8f7 <2 f1c4 g8f6 h5f7 1-0:checkmate",
  "left": [600000, 598700, 595200, 594100, 589400, 591800, null, 587000, 588300, 584500, null],
  "now": [584500, 588300],
  "aids": [],
  "played": [1799171026000, "k7q2m4xa"],
  "notes": {
    "you": ["w", [0, ""]],
    "l:49396985ddc9": [{"m": "g7g6", "from": "916ad30524fb", "n": 1}, [1799171330000, "k7q2m4xa"]],
    "l:30c141d6ad5e": [{"m": "h5f3", "from": "49396985ddc9", "n": 1}, [1799171332000, "k7q2m4xa"]]
  },
  "review": {
    "moves": "03453ca016dc09bb",
    "engine": "stockfish-19",
    "net": "1a298aa575a0",
    "size": [300000, 3000000],
    "maia": "maia3-23m-1",
    "level": [1230, 1067],
    "scores": [[41, 20], [23, 22], [32, 10], [-24, -22], [-23, -85], [-17, -3], ["#1", -266], null],
    "lines": ["e2e4 c7c5 g1f3 b8c6 c2c3 g8f6", "e7e5 g1f3 b8c6 d2d4 e5d4 f3d4", "g1f3 b8c6 f1c4 g8f6 f3g5 d7d5 e4d5 c6b4 e1g1 h7h6 g5f3 e5e4", "d7d6 f1c4 g7g6 h5d1 g8f6 d2d3 f8g7 g1f3 c7c6 e1g1 b7b5 c4b3", "f1c4 g7g6 h5f3 g8f6 g1e2 f8g7", "g7g6 h5f3 g8f6 g1e2 c6a5 d2d3 d7d6 h2h3 a5c4 d3c4 f8g7", "h5f7", null],
    "found": [[680, 680], [623, 623], [53, 612], [448, 97], [789, 789], [72, 678], [778, 778]],
    "key": {"6": [{"s": -27, "l": "g7g6 h5f3 g8f6 g1e2 f8g7 b1c3 e8g8 d2d3 a7a5 a2a3 c6d4 e2d4"}, {"s": -4, "l": "d8e7 b1c3 c6d4 h5d1 c7c6 a2a4 e7g5 e1f1 g5g6 g1f3 d4f3 d1f3"}, {"s": 18, "l": "d8f6 b1c3 f8c5 g1f3 g8e7 d2d3 d7d6 c1e3 c8e6 e3g5 f6g6 h5g6"}]},
    "puzzles": []
  },
  "del": {"on": false, "at": [0, ""], "seen": null}
}
```

**A day,** with the chosen puzzle rating, a missed puzzle and your Chess.com rating:

```json
{
  "v": 1,
  "device": "k7q2m4xa",
  "day": "2027-01-05",
  "e": {
    "ca978112ca1b": [{"t": "start", "r": 1000}, [1799161930000, "k7q2m4xa"]],
    "3e23e8160039": [{"t": "try", "p": "0aBcD", "r": 1104, "rd": 77, "ok": false, "wrong": "g5f7", "ms": 31000, "how": "session"}, [1799162030000, "k7q2m4xa"]],
    "2e7d2c03a950": [{"t": "rating", "site": "chess.com", "pool": "rapid", "r": 1050}, [1799162930000, "k7q2m4xa"]]
  }
}
```

**The settings,** after a few changes:

```json
{
  "v": 1,
  "e": {
    "resigns": [true, [1799165930000, "k7q2m4xa"]],
    "new": [{"strength": 1000, "style": "natural", "side": null, "clock": "600+0", "opening": null}, [1799170930000, "k7q2m4xa"]],
    "name:chess.com:Example_1050": [true, [1799163930000, "k7q2m4xa"]]
  }
}
```

**The same game, deleted and emptied:**

```json
{"v": 1, "id": "50d858e0985ecc7f60418aaf0cc5ab58", "of": null, "gone": true, "del": {"on": true, "at": [1799171830000, "k7q2m4xa"], "seen": "67fb6d3c7b1c9d62"}}
```

| Test | Input | Result |
|---|---|---|
| JSON text | An object with the keys `b` (1, null and `1/2-1/2` in a list) and `a` (é, a space, x in double quotes, a line feed) | `{"a":"é \"x\"\n","b":[1,null,"1/2-1/2"]}` |
| Fingerprint | That text | `417280aac05bebe1` |
| `review.moves` | The example's log | `03453ca016dc09bb` |
| `seen` | The example game | `67fb6d3c7b1c9d62` |
| Place | After `e2e4 e7e5` | `79b1cff4a7ce` |
| Number for the computer's reply | The example's ID, and its log up to `d1h5` | `f37df92b3d1b1859`, which is 0.951141 |
| Second version's ID | iCloud has the example game, but with `g7g6` in place of `g8f6` | `030613d8fe9cc489a2a148a05f80526f` |
| ID of an import | `lichess.org/AbCd1234` | `2626b416147a22784067656e322848b4` |
| ID of an import | `chess.com/live/1234567890` | `d8fa920425ac491ef154614ec9dc330f` |
| ID of an import | No address and no FEN, `e2e4 e7e5`, Anna, Ben, 2026.11.01, 18:22:05, `*` | `7a9c004de6f1c10fae4e060c2dc7496c` |
| Accuracy | The example game, ignoring that it's too short | White 90.9, Black 19.1 |
| Pairing, step 1 | iPhone's key: `04` and 64 bytes `11`. Mac's key: `04` and 64 bytes `22`. iPhone's number: 32 bytes `33`. | `67acf6230745bb6659db535e41e6aec8cd9e52002ba43abe3a05ea12f60a2e46` |
| Pairing, the code | The same, and the Mac's number: 32 bytes `44` | 116085 |
