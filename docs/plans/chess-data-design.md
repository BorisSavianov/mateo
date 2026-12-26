# Chess app: data and systems design

Status: written on 2026-12-26 for Phase 5. You decided six points yourself. They carry a D number. Everything else was Claude's proposal (A-018 to A-024), which you accepted by starting Phase 6 (D-038). Nothing here authorizes code.

IDs such as D-033 refer to the [decision log](chess-decision-log.md). The exact fields, formulas and messages are in the [data reference](chess-data-reference.md), which you don't need for judging this document. "Measured" and "simulated" mean throwaway tests on your Mac, with details in the [research notes](chess-research-notes.md#phase-5-data-and-systems-design).

## In short

- **Each device keeps everything itself** and works without internet. iCloud only carries changes between them.
- **The app stores what happened:** moves, puzzle attempts, settings. Ratings, labels and statistics are worked out from that. So two devices with the same records show the same thing.
- **When both devices changed something, fixed rules combine the changes.** Where that isn't possible, both versions are kept. You are never asked to choose, and nothing disappears silently.
- **The rules hold up in simulation:** 18,000 random histories with two devices, lost connections, crashes and wrong clocks ended without a difference or a loss.
- **The sync rules haven't run in the real iCloud.** The database and a direct link have since run on your two devices, in Phase 6, and general records went through iCloud in milestone 2.

**One point changed a number you had accepted.** A move becomes a blunder when it loses 20 points of winning chance, not 15 (A-018, under [Labels](#labels)).

## The choices at a glance

| Topic | Choice | Instead of | Status |
|---|---|---|---|
| Repetition and fifty moves | The game ends on its own | A draw you have to claim | Yours, D-032 |
| Deleted games | Wait thirty days | Gone at once | Yours, D-033 |
| Slips without a provable reason | Only the better line | Careful observations | Yours, D-034 |
| Brilliant | About once in forty games | Once in 20 or in 110 | Yours, D-035 |
| A hopeless computer | Plays on, unless you let it resign | Always one or the other | Yours, D-036 |
| Accidental stalemates | As often as people | Never | Yours, D-037 |
| Blunder limit | 20 points lost | 15 | Accepted, changes the architecture |
| What is stored | What happened | Results such as ratings and labels | Accepted |
| What syncs | Three kinds of record | Many small records | Accepted |
| Conflicts | One rule for each kind of data | The last change wins, or asking you | Accepted |
| Unfinished games | As many as you like | One at a time | Accepted |
| Missed puzzles | Back after three days, until solved once | Several repetitions | Accepted |
| Draw offers to the computer | Accepted when it has nothing left to win | Left to Maia-3 | Accepted |
| Imported games | The app asks once which player is you | You set it for each game | Accepted |

## How your data is kept

![Each device keeps its own records and works out what you see from them. iCloud carries changed records between the devices. While they play each other, moves and clocks also travel over a direct link.](chess-data-flow.svg)

There are three kinds of record:

| Record | What's in it | Typical size |
|---|---|---|
| Game | Players, every move with the time left, your variations, the review | 1 KB, or 7 KB with a review |
| Day | The puzzles you tried on one device on one day | 2 KB |
| Settings | Your choices | Under 1 KB |

**Why store what happened:** a stored rating can be wrong on one device and right on the other. A list of attempts can't, because both devices replay the same list. Better rules in a later version also improve your old games at once.

**Why only three kinds:** each kind needs its own rule for conflicts, and each rule can be wrong. The cost: when a review finishes, the whole game is sent again, about 7 KB.

**Also considered:** a record for every review, attempt and setting. An earlier draft worked this way. It needed more rules, reviews could arrive before their game, and Apple's bookkeeping for each record took most of the space.

## Games and moves

A game is a list of events. In this short one, White gives up the queen, takes that back and mates a few moves later:

```text
e2e4 e7e5 d1h5 b8c6 h5f7 e8f7 <2 f1c4 g8f6 h5f7 1-0:checkmate
```

- **A move** is written as its two squares, such as `e2e4`. A promotion adds the new piece, and castling is the king's move. That's the form engines use, so nothing has to be translated. You always see `e4` or `Nf3`.
- **`<2` is a takeback** of two half-moves: your move and the reply. Nothing is ever taken out of the list, so a longer version of the same game is always the later one.
- **The end** is an event too, with its reason.
- **The time left** is stored for every move. A takeback also puts the clocks back.
- **A game that used a hint or a takeback** is recognised from its record, and doesn't count toward your strength estimate (A-003).
- **A finished game never changes.** Your variations are kept beside its moves. Playing on from one of its positions starts a new game.
- **You can have several unfinished games.** Play shows the latest first, and you can delete one without a result (A-042).

### Game history

- The list shows the players, result, date, opening, accuracy and the small graph. You can search by name, opening and event.
- Measured on your Mac with 5,000 reviewed games and 15,000 puzzle attempts: the database takes 45 MB. It answers a search in under a thousandth of a second, and finds a game with its review just as fast.

### Imported games

- Everything in a PGN file is kept, also comments and marks the app doesn't use, and written back when you export.
- The first time, the app asks which player is you. It remembers the name for later files.
- Importing the same file twice, or on both devices, doesn't create copies. Importing a game you had deleted brings it back.
- A game played in on the analysis board becomes a normal game with "Add to Games", so you can review it. The app asks for the names and the result, both optional.

## Reviews

**What is stored:** Stockfish's scores and lines for every position, Maia-3's chance for each move, and what made them: engine, search size and rating level. Labels, reasons, accuracy and key moments are worked out from these figures whenever you open the review.

### Labels

A move is judged by the winning chance it loses against the best move, out of 100. The rules were set on 240 sides of real games at about 800 to 1200 on Chess.com.

| Label | When | For each player |
|---|---|---|
| Inaccuracy | Loses 5 or more | 2.9 a game |
| Mistake | Loses 10 or more | 1.9 a game |
| Blunder | Loses 20 or more | 1.7 a game |
| Missed win | The opponent had just slipped, you were clearly winning, and your move gives that away but leaves you in the game | One in 3 games |
| Opening | A known opening position | At the start |
| Best | The best move, and the next best loses at least 5 | About 4 a game |
| Strong | The best move, the next best loses at least 10, and fewer than a third at your level find it | One in 5 games |
| Brilliant | A sound sacrifice that is clearly the best move, and that fewer than a third find | One in 46 games |

Every other good move gets no pin, and neither does an only legal move. Strong and Brilliant appear only once a second search, ten times deeper, agrees.

**Why 20 instead of 15 for a blunder:** Chess.com's published bands are 5, 10 and 20, so your app and the site you play on will mostly agree. Counted by lost winning chance alone, 15 would mean 2.7 blunders a game instead of 1.9, and the worst label would lose weight.

**How sure is it?** Chess.com adjusts its bands to the player's rating and doesn't publish how. Single moves will differ.

### Reasons

A slip gets a reason only if the board proves it (D-015, D-034): a mate allowed or missed, or material lost or missed, with the pattern behind it where one fits. There are 15 patterns, such as a fork, a pin or a piece left unprotected. Each comes with the squares that prove it.

| Of your likely slips | Get some reason | A mate or a named pattern |
|---|---|---|
| Blunders | 74% | 43% |
| Mistakes | 46% | 16% |
| Inaccuracies | 40% | 12% |

"Some reason" includes plain ones, such as "Loses a knight" with the line that shows it. The rest show the better line only. This answers the open point of Phase 4 (R-005): most blunders get explained, but more than half of the mistakes don't.

## Puzzles and ratings

### Puzzle records

Every attempt is stored with the puzzle, its rating at that moment, whether you solved it, your first wrong move and the time you took. Attempts never change.

- **Missed puzzles** come back after three days. If you miss one again, it returns after three more. Once solved, it's done. At your likely rate that's about four old puzzles a day next to ten new ones. Asking for two correct solutions would make it nine. Studies show that a gap helps, but hardly which one.
- **The daily puzzle** comes from a fixed list of 2,000 in the app, rated 1000 to 1500, so both devices show the same one without internet. It counts for your rating. Lichess picks its own daily puzzle from those rated 2150 to 2300, too hard for your level.
- **From your own games:** a position where one move was clearly best, and you missed a win or a save. That's about three in ten of your games. Only the best move counts there, because every other one is much worse.

### Rating history

- **Your puzzle rating** and its curve are replayed from the attempts with Glicko-1, in the order you made them. If you solved puzzles on both devices while offline, both get the same result once they've synced. Older points on the curve can shift slightly then.
- **Your strength estimate** uses the same method on your counted games against the computer. It appears after ten games, as a range of about 110 points each way. In a simulation that range was right for seven players in ten.
- **Your Chess.com ratings,** if you enter them, are kept with their dates. After ten games they also correct the opponents' labels (A-017). In the simulation, an average error of 120 points fell to about 85.

## Settings

| On both devices | On each device alone |
|---|---|
| Whether the computer may resign, its pace, your last choices for a new game, your names on other sites | Sound, haptics, high contrast, iCloud on or off, the chess clock's times, the open analysis board |

If you change different settings on both devices, both changes stay.

## Local storage

- Everything of yours is in one SQLite database file. The records in it are the original. Lists, search and ratings are kept beside them and can be rebuilt from them in seconds.
- Every move is saved before the opponent is asked to reply. That takes about a third of a millisecond.
- The puzzles and opening names are in a second file that ships with the app and never changes.
- **To remove everything,** delete the app on both devices and its data in your iCloud settings. The keys the devices use to recognise each other may stay in your Keychain. They contain nothing about you or your games.

## iCloud storage

- The app uses your private iCloud storage. Every record is one encrypted field, plus a number for its format. With Advanced Data Protection on, not even Apple can read the contents.
- **What stays readable to Apple** are the names, sizes and dates of records. The names show on which days you practised and with how many devices. Someone who has them could also check whether a particular public game was imported.
- **What sync has to know:** which records iCloud doesn't have yet, how far this device has read iCloud's changes, and when and where each setting, variation and deletion was last changed. All of it is saved together with the data, so a crash can't separate them.
- An unfinished game is sent when you leave the app, when it ends, and at most once a minute in between. Everything else goes to Apple's sync right away.
- **iCloud full, signed out, or its data deleted:** the app keeps everything on the device, says so in one line, and never deletes or uploads anything again without asking. The same goes for a different iCloud account: the app asks whether to add your games to it. If you'd rather keep them on this device, it turns iCloud off.

**Why one generic field:** Apple's permanent storage layout can be extended but never changed (R-010). This layout never has to change, because the app itself decides what's inside. The cost is that Apple's web console can't show the contents, which only matters to a developer.

## Conflict resolution

This is what happens when both devices changed something before they could sync.

| What | What happens |
|---|---|
| One device played on, the other didn't | The longer game counts |
| Both played on differently | Both are kept. The second appears as "Second version" in the list. |
| One device finished the game, the other played on | Both are kept |
| Your variations | All stay. For the same line, the later change counts. |
| Reviews of the same game | The one from the newer engine, or the more complete one |
| Puzzle attempts | All stay |
| Settings | The later change of each setting |
| Deleted here, changed there | The game stays, because the deletion didn't know about the change |
| Deleted here, only opened or reviewed there | It's deleted |

**Later** is decided by the devices' clocks, but a device never stamps a change earlier than anything it has already seen. A wrong clock therefore can't bring back an older setting that you had seen replaced.

**An example:** you begin a game on the Mac in the morning. On the way to work you play on with the iPhone, without internet. In the evening the Mac still shows the morning's position, and you make a different move there. When the iPhone connects again, the two versions part at that move. The Mac's stays the game, because it reached iCloud first. The iPhone's becomes a second version that you can continue or delete. Both devices then show the same two games.

**Also considered:** the last change wins, as in Apple's automatic sync. In the same simulation that went wrong in 97% of histories, mostly because one device's changes disappeared. Asking you which version to keep would interrupt you for something that can simply keep both.

## Deleting

A deleted game waits in Recently Deleted for thirty days on both devices (D-033). After that, its contents are removed on both devices and in iCloud. A tiny marker stays, so that a device that was switched off for months doesn't bring the game back. The exception is on purpose: if you had changed the game on that device and it never got to send this, the game returns with your change.

Each device counts the thirty days by its own clock, from the moment it learns of the deletion. So it doesn't matter if the two clocks differ.

## Offline behaviour

| What | Without internet |
|---|---|
| Playing the computer, reviews, puzzles, imports, search | Everything works |
| Mac against iPhone | Works over the direct link |
| Sync | Waits, and keeps everything it hasn't sent. How Apple's service behaves after many months offline is untested. |
| The scanning model's download | Needs internet once |

You never have to do anything to catch up. The app has no "offline mode", because it always works this way.

## Data migration

- **Your database** is copied before a new version changes its layout. If anything fails, the copy is put back and the app says so. If there's no room for a copy, nothing is changed.
- **Your two devices can run different versions.** A newer app's extra details survive a trip through the older one. If the older app can't read a record at all, it leaves it alone and says "1 game needs the newer version of this app."
- **An older app never opens a newer database.** It says so and changes nothing.

## Mac against iPhone

The Mac keeps the official game, as you accepted in Phase 4. New are the exact messages and what happens after a break.

- The iPhone announces itself and the Mac calls it (D-055).
- Each device saves a move before it sends it. The iPhone can be ahead by one move of its own at most.
- After every new connection, the devices compare the whole game first. Only then does the board open and the clock run.
- If a move got lost on the way, it's sent again. If the Mac lost its last move in a power cut, it takes it back from the iPhone.
- Each clock is measured on the device of the player whose time is running. Only that device can say that its player's time is up. White's first move doesn't use any time.
- A draw offer stands until the other player moves or answers.
- After a lost connection or a restart, the game opens again by itself. After "Finish later" it waits, until one of you invites the other to go on with it.
- If iCloud Keychain hasn't passed on the devices' keys, each uploads its own again (D-057). If that doesn't help, both show the same six digits, and you confirm them on both. How the digits come about is now worked out, so that nobody in between can fake them.

**Simulated:** 200,000 games with 1.29 million broken connections and 799,000 restarts. No game ended with different positions or clocks, and no move was doubled. None was lost either, except a last move that a power cut wiped before the other device had it. In one game a clock ran for 26 seconds before the break was noticed, because messages from before the break arrived late.

## How the computer behaves

- **Your draw offers:** it accepts in an ending when its chances are about even or worse, and earlier only when it's clearly worse. On 1,039 real draw offers this rule would have accepted 21%. People accepted 9%, but often refused positions with nothing left to play for. It never offers a draw itself.
- **Resigning,** if you switch it on: at least five points of material behind and next to no chance, at four of its turns in a row.
- **Stalemates:** when far ahead, moves that stalemate you become four times less likely. At the 800 setting, about 7 in 100 played-out games then end in stalemate, and 3 to 4 at 1000 and above. For people at your level it's about 5.
- **Styles** shift the odds among moves the opponent would consider anyway. The effect is mild on purpose. Aggressive gives about 40% more checks, solid over 50% more even trades. Neither changed the strength measurably. Tricky plays about 50 points stronger, so its label says so. Doubling the effect cost aggressive about 35 points and hardly changed its play.

## How your devices stay consistent

1. **One original for each device.** Nothing waits for the other device or for iCloud.
2. **The same records.** Every change is marked as unsent until iCloud has it. Every record that arrives is merged, whichever comes first and however often.
3. **The same rules.** Merging two versions gives the same result on both devices, including the number of a second version. So there is never a disagreement about who is right.
4. **The same results.** Labels, ratings, lists and the daily puzzle come from the same records by the same rules. The computer's reply is drawn with a number that comes from the game itself. So both devices would normally choose the same one, as long as they have the same model.

Until they've synced, the devices can differ. They can also differ while they run different versions of the app, for example in a label whose rule has changed.

**How long does syncing take?** Apple says usually seconds, without a guarantee. The app also asks whenever you open it, and every 30 seconds while it's open if nothing was announced (D-056).

## What has been tested

| Part | How | Result |
|---|---|---|
| Sync rules, two devices | 18,000 random histories of 60 steps each, with lost answers, crashes, wrong clocks, reinstalled apps, an emptied iCloud and an older app version | No difference, nothing lost |
| The same with three devices | 18,000 histories | 2 small flaws: a game you had brought back was deleted again. Nothing lost. |
| Whether these tests notice mistakes | 48 deliberately wrong rules, for sync, the device link and invitations | They caught 46. The other two never did harm. |
| Mac against iPhone | 200,000 games, and 9,000 evenings of invitations and games put off | See above. Both devices always agreed on which game was open. |
| Database | 5,000 and 20,000 games on your Mac, with ordinary SQLite | Fast enough by a wide margin |
| Labels and reasons | 120 to 1,529 real Lichess games at your level | The counts above |
| Computer's behaviour | Games against itself, and real positions | The figures above |

The reviewers of this document found faults in earlier versions of these rules, such as deleted games that never left iCloud. The figures are from the corrected rules.

**Tested since:** in Phase 6, the GRDB library and a direct connection between your two devices over Wi-Fi. In milestone 2, a direct connection without a network, general records through iCloud, and iCloud and the connection at the same time.

**Not tested:** the sync rules in the real iCloud, pairing by code, the resign rule, and whether the styles feel different when you play them.

## Where this differs from earlier documents

1. A blunder starts at 20 points, not 15.
2. Exposed kings and weak pawns are no longer reasons (D-034).
3. The computer may stalemate you now and then (D-037).
4. Reviews are part of their game, not records of their own.
5. The devices no longer remember "the last version both had". The tests showed that the rules work without it, which removes a source of errors.
6. Games gets a Recently Deleted list, and Settings gets the resign switch.
7. Stockfish judges your draw offers, not Maia-3.
8. Records say which format they need, not which version of the app wrote them.
9. A solved puzzle shows the names of its patterns and the line. The sentence on the drawn puzzle screen is only an example, because the app writes one only where it can prove it.

## Left for later phases

- **Phase 7:** the order of work. In the [roadmap](chess-roadmap.md), a small version of sync and of the device link comes in milestone 2, because they're the least certain parts.
