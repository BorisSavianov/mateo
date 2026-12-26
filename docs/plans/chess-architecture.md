# Chess app: architecture

Status: written on 2026-12-25 for Phase 4 and corrected on 2026-12-26 after a review. You decided five points yourself. They carry a D number. Everything else was Claude's proposal (A-012 to A-017), which you accepted by starting Phase 5 (D-031). It was updated on 2026-12-26 with the results of Phase 5, whose details are in the [data design](chess-data-design.md), and of Phase 6, which are in the [performance strategy](chess-performance.md). Nothing here authorizes code.

IDs such as D-027 refer to the [decision log](chess-decision-log.md). "Measured" means Claude ran it in a throwaway test on your MacBook Air (M4, 16 GB, macOS 27.4). Figures from your iPhone 16 are marked as such. Sources are in the [research notes](chess-research-notes.md#phase-4-architecture).

## In short

- One app for both devices, written in Swift and SwiftUI.
- Every move goes through the same rules and into the same saved game, whether it comes from you, the computer or your other device.
- Two engines do the thinking, both on the device. Maia-3 plays like a person. Stockfish judges positions.
- Each device keeps its own database, and iCloud copies changes between them. If both devices played on in the same game, both versions are kept.
- The Mac and iPhone connect directly, encrypted, without internet.
- The app contains two outside code libraries: Stockfish and GRDB.

**One point changed the scope you approved.** The app can't tie its opponents' ratings to real ones from your results alone. It also needs your Chess.com rating, which you can enter in Settings (A-017, under [Ratings](#ratings)).

## The choices at a glance

| Topic | Choice | Instead of | Status |
|---|---|---|---|
| Versions | iOS 27 and macOS 27 | Older versions too | Yours, D-026 |
| Licence | GPL v3 or later for our code | AGPL v3 | Yours, D-027 |
| Saving and sync | Our own rules, with GRDB for the database | Apple's automatic sync | Yours, D-028 |
| Board scanning | Its model downloads on your first scan | A fully free model, or no scanning | Yours, D-029 |
| Pieces | Ready-made images | Live 3D | Yours, D-030 |
| Interface | SwiftUI, one app for both devices | AppKit and UIKit, or a cross-platform tool | Accepted, D-031 |
| Chess rules | Our own module | chesskit-swift | Accepted, D-031 |
| Game state | One session per game | A state framework | Accepted, D-031 |
| Opponent | Maia-3 with 23 million parameters, on Core ML | 5 or 79 million, or Core AI | Accepted, D-031 |
| Opponent ratings | Rough at first, tied to your Chess.com rating if you enter it | Your results alone | Accepted, D-031, changes the scope |
| Analysis | Stockfish 19, one thread for each position | Leela Chess Zero | Accepted, D-031 |
| Puzzle rating | Glicko-1 | Elo or Glicko-2 | Accepted, D-031 |
| Mac to iPhone | Network framework, with the Mac in charge | Multipeer Connectivity | Accepted, D-031 |

## How it fits together

![Every move goes through one game session, which checks it against the rules, shows it and saves it. Reviews and puzzles work from the same storage, which can sync through iCloud.](chess-architecture.svg)

When you move a piece:

1. The board asks the game session where the piece may go. The session asks the rules.
2. You put the piece down and the rules check the move. If it's illegal, the piece goes back.
3. The board shows the new position at once, and the move is saved.
4. The session asks the other side for its move: Maia-3, Stockfish or your other device.
5. The reply goes through the same check. A faulty engine or a bad message can't put an illegal move on the board.

### Modules

The code is one app and one local package, split into modules.

| Module | What it does |
|---|---|
| ChessCore | Positions, legal moves, draws, notation, PGN and FEN |
| GameSession | Runs one game: whose move it is, clocks, takebacks, hints, pace, the result |
| Engines | Runs Stockfish and Maia-3, and picks the opponent's move |
| Review | Scores a game, labels moves, finds reasons, writes the summary |
| Training | Puzzle rating, sessions, next puzzle, strength estimate |
| Storage | The database, search, the puzzle collection and iCloud sync |
| DeviceLink | Finds, trusts and talks to your other device |
| BoardUI | The board, pieces, pins, arrows, advantage graph, sounds and haptics |
| App | Screens, menus, camera and settings. It connects the modules. |

**One rule:** apart from App, a module may use ChessCore and no other module. For example, Review asks for "something that can score a position", and the app hands it Stockfish. A test hands it fixed scores instead. A check that runs with the tests enforces the rule, because Xcode alone doesn't always notice when it's broken.

### Features without a section of their own

| Feature | Module | How it works |
|---|---|---|
| Natural pace or instant replies | GameSession | Maia-3 answers in a millisecond, so the wait is added on purpose. It's longer when several moves look equally likely, up to about five seconds (A-008). |
| Hints in two steps | GameSession | Stockfish finds the move. You see the piece first, then the square. |
| Takebacks, resigning, starting again | GameSession | The first two are events in the game, saved like a move. Starting again opens a new game with the same settings. |
| Draw offers to the computer | GameSession | Stockfish estimates the computer's chances, which decides its answer |
| Chess clock | GameSession | The same clock that games use, without a board |
| Suggested opponent | Training | The strength against which you'd score about half |
| Opening names | Storage | The app looks up the position, so a different move order still finds the name |
| Search in the library | Storage | Works on the device, without internet |
| "Find a better move" | Review | Stockfish checks each move you try |
| Your own variations | ChessCore | A game is a tree of moves, so any move can branch |
| Analysis board, setting up a position | App | The same board, with you playing both sides. A switch asks Stockfish for the best lines (D-048). |

### What Apple provides

| For | Apple's framework |
|---|---|
| Screens, gestures and haptics | SwiftUI, with AppKit and UIKit where it falls short |
| Advantage graph and statistics | Swift Charts |
| Sounds and camera | AVFoundation |
| Maia-3 and the scanning model | Core ML |
| iCloud sync | CloudKit |
| Mac to iPhone | Network |
| Keys and fingerprints | CryptoKit and Security |
| Tests | Swift Testing and XCTest |

## Languages, tools and versions

- **Swift 6** throughout, with its strict checking on. It catches two parts of the app changing the same data at once, which matters because engines, sync and the device link all work in parallel.
- **C++** for Stockfish, unmodified, and for a small layer of our own around it. Swift can't use its main class directly.
- **Python** only for two preparation scripts, which convert Maia-3 and build the puzzle collection. The app contains no Python.
- **iOS 27 and macOS 27** (D-026). Your devices run 27.4, so there is one version to support and no workarounds. The cost is that anyone else needs these versions too.
- **Apple silicon only.** The engine isn't built for Intel Macs.
- **One app target** for both devices, with one identifier, so they share iCloud data and keys.
- **A yearly step:** an app you install from Xcode stops opening after 365 days, or after 7 with a free account. Installing it again from Xcode renews it and keeps your data.
- **Ready for more languages** (D-013). All wording sits in one of Apple's string catalogs. Reasons are stored as facts, such as "fork, knight, e5", and turned into a sentence only when shown.

**Also considered:** Mac Catalyst, which runs the iPhone app on the Mac and feels less like a Mac app. Flutter or React Native, which would fight the native feel your brief puts first.

## Chess rules

**Choice:** our own Swift module.

**Why:** chesskit-swift is the best Swift library Claude found. Measured, it got every legal move right in 518,468 test positions. But it refuses PGN files with Windows line endings, `;` comments, escaped quotes or `0-0`. It drops `?!` marks, accepts positions without kings, and treats a loaded checkmate as still in progress. PGN files are how your Chess.com games come in (D-017). The review also needs to know which pieces attack which squares, and the library keeps that private.

**Also considered:** a modified copy of chesskit-swift, where Claude would replace most of the parts that matter. Stockfish as the referee, which is correct but doesn't read PGN.

**Risk:** move rules are easy to get slightly wrong. The tests compare our legal moves with Stockfish's on the standard positions and on thousands of random ones.

- Positions are small values that get copied, never shared, so the review can try out lines without touching your game.
- A position you set up, import or scan must be possible before an engine sees it: one king each, no pawns on the first or last rank, no more pieces than promotion allows, and no king that could be captured at once. Stockfish has the same limits.

## Game state

**Choice:** one GameSession for each game in progress. It holds a single value describing the whole game, and changes it only through named events: a move, a takeback, a draw offer, a resignation, time running out.

**Why:** the screen, clocks, engine and other device can't disagree, because they all read the same value. The same events always give the same game, so it can be tested without a screen.

- **The session works on the main thread**, because its work should take well under a millisecond. Engines, saving, sync and the device link run elsewhere and never hold up the board.
- **Late replies are dropped.** Each request names the position it's about. If you took a move back meanwhile, the engine's answer no longer counts.
- **Clocks** use the system's steady timer, not the time of day. Against the computer they stop when you leave the app (A-013).
- **Every move is saved** before the opponent is asked for a reply. A crash loses nothing. A sudden power cut could cost the last move.

**Also considered:** The Composable Architecture, which is strict and testable but adds a dozen packages and its own way of thinking. One store for the whole app, which ties unrelated screens together.

## Computer opponents

**Choice:** Maia-3 with 23 million parameters, at half precision, run by Core ML on the Neural Engine.

| Measured on your Mac | 5 million | 23 million |
|---|---|---|
| Size | 11 MB | 46 MB |
| Time to choose a move | 0.5 ms | 1.1 ms |
| Same first choice as the original model | 401 of 402 | 399 of 402 |
| Largest error in a move's chance | 0.8 points in 100 | 0.6 points in 100 |

- **Which size:** when the two played each other, the larger one scored as if it were 83 ± 28 rating points stronger at 1600, and about the same at 1000. The 79-million version is a 316 MB download. With another runtime, it used 755 MB of memory on an iPhone 16 Pro Max.
- **Half precision** stores each number in half the space. The errors above are too small to matter when moves are drawn by chance. But another project, Emula, rejected it for missing a stricter limit, and without the Neural Engine the error grows to 3 points. On your iPhone's Neural Engine it agrees as closely as on the Mac: 397 of 400 first choices, and at most 0.72 points off. So full precision, at 92 MB, isn't needed.
- **Loading** takes about a second on your Mac. On your iPhone it took two seconds the first time after installing, then 0.03. The app loads it in the background as soon as it starts.

### Choosing a move

1. In the opening you chose, it follows the known moves for as long as you do.
2. After that, Maia-3 looks at the last eight positions and gives every move the chance that a player of that rating would play it. The app removes illegal moves, which the model doesn't do itself.
3. The style shifts the chances among the plausible moves only. Aggressive favours checks and attacks on the king, and avoids trades. Solid favours trades and a safe king. Tricky favours moves whose most natural reply is a mistake.
4. When it's far ahead, moves that stalemate you become four times less likely, and it never repeats a position for the third time.
5. The app draws one move at random by those chances. The opponent varies its games and makes a person's mistakes.

**Why step 4:** Maia-3 doesn't look ahead or notice repetitions. In test games against itself at setting 800, a side at least five pawns ahead won only 65% of the time, and 13 of those 80 games were stalemates. People stalemate too, so a weaker opponent may still slip now and then, about as often as they do (D-037). With the rule as it stands, it wins 73% at 800 and 86% at 1200.

### Ratings

Maia-3's settings aren't playing strength. Public Lichess bots running the 79-million version have been rated in games against people, and ChessGoals publishes a table for converting between the two sites. Together they give a starting point.

| Maia-3 setting | Bot's Lichess rating, blitz / rapid | Rough guess on Chess.com rapid |
|---|---|---|
| 600 | 880 / 1000 | below 800 |
| 800 | 1144 / 1139 | 600 to 900 |
| 1000 | 1290 / 1245 | 750 to 1100 |
| 1200 | 1395 / 1458 | 1150 |
| 1400 | 1478 / 1558 | 1250 |
| 1600 | 1638 / 1649 | 1400 |
| 1800 | 1716 / 1753 | 1550 |
| 2000 | 1937 / 1920 | 1750 |
| 2200 | 2207 / 2129 | 2050 |

**The guess is weakest around your own level.** The published table starts at about 800 on Chess.com rapid, so the first three rows lie partly or wholly below it.

How far off could a label be? Probably up to about 300 points at the ends. Four things make it uncertain:

- **Conversion:** the table itself is good to about 100 to 150 points.
- **How the bots choose:** the original engine draws moves by chance unless told otherwise, as our app does. The bots probably do too, but their pages don't say. If they always play their first choice, all our labels are about 270 points too high on top of that.
- **Size:** our model is smaller than the bots'. The match in Phase 6 showed that this hardly matters. Against itself, settings 600 and 2000 were about 780 points apart. The bots, playing people, are 920 to 1,060 apart. The two were measured differently, so this is only a warning.
- **Few games:** the bot at 2200 has played fewer than 50 in each speed.

What makes the labels better:

1. **A match against the larger version**, with both drawing moves by chance. This was done in Phase 6: ours was level at 1000 and about 40 points weaker at 2200, so the ratings stay as they are.
2. **A match for each style** against the natural version, at several settings. The difference corrects that style's label (D-014).
3. **Your own results.** They show which opponents are too strong or too weak compared with each other.
4. **Your Chess.com rating, if you enter it (A-017).** Your results alone can't show where the whole scale sits, because the app has no other link to Chess.com. The scope promised that labels correct themselves from your results. This makes that depend on one optional number in Settings. Without it, the scale stays at the first estimate.

The app always writes "about" in front of the number.

**Range offered (A-016):** from beginner level, below 800, to roughly 1900, then Stockfish at full strength. Another project, LevelRL, reached levels below setting 600 by making the draw more random, so the range can grow downwards if you want.

### Core ML or Core AI

Core AI is new in iOS 27 and macOS 27, and Apple now steers neural networks towards it. Core ML isn't deprecated, and Emula already runs this model with it on iPhones. Claude found no Maia-3 version for Core AI, and projects that contain Core AI models need an extra Xcode component. The model sits behind one small interface, so switching later means changing one place.

**Also considered:** ONNX Runtime, another library, with a download of about 40 MB. MLX, which has no Neural Engine support. Stockfish with limited strength, which starts at 1320 and doesn't err like a person.

## Analysis engine

**Choice:** Stockfish 19, unmodified, inside the app with its full 98.5 MB network. This settles A-001.

**Why:** it's among the strongest engines there are, its licence matches ours, and Lichess's app runs it on iPhones. Measured:

- It builds for Mac, iPhone and simulator without changes, inside an ordinary Swift package.
- It's ready in 0.2 seconds and stops within a tenth of a millisecond.
- Two searches at once use about 330 MB of memory, and four use 420 MB. A whole review takes about 500 MB on both devices.

### The same answer every time

With four threads on one position, Stockfish's answer changes slightly from run to run. In a test on 50 positions, 48 scores and 6 best moves were different the second time. So a review of the same game could change its labels.

The app gives each position one thread instead, and works on several positions side by side. Two runs then agreed on every score and every move, in about the same time: 3.1 seconds against 2.9. The searches share one copy of the network, which saves about 350 MB with four of them.

### Four rules that keep it safe

1. **Check the network file first.** Used the standard way, Stockfish closes the whole app if the file is missing. In tests, a layer of our own refused the file and kept running. Stockfish doesn't notice a few wrong bytes, so the app also checks the file's fingerprint, which takes 0.04 seconds.
2. **Send only possible positions.** Stockfish refuses an impossible one, and must not search after that. Our layer makes sure it doesn't.
3. **Keep memory and threads small.** Stockfish closes the app if it can't get either.
4. **Your game comes first.** A hint goes before a review in another window.

Closing an engine frees its memory for reuse, but the system still counts it as the app's. A small addition of ours, compiled in beside Stockfish's unchanged code, gives it back. On the Mac, 449 MB fell to 177.

**Also considered:** Leela Chess Zero, whose strength comes mainly from large networks on graphics chips. Lichess's 1.1 MB network, which needs a modified engine. Talking to Stockfish in text commands, as Lichess's app does, where an impossible position closes the app.

## Review pipeline

1. **First pass.** Stockfish scores each position by looking at 300,000 positions beyond it. The graph grows as it goes.
2. **Second pass.** Key moments, about ten in a game, get 3 million positions and the three best lines.
3. **Your level.** Maia-3 says how likely players at your rating are to find each move. The app uses the rating written in an imported game, the one you entered, its own estimate, or 1000 if there's nothing else.
4. **Labels.** Losing 5, 10 or 20 points of winning chance, out of 100, makes a move an inaccuracy, a mistake or a blunder. Brilliant and Strong also need Maia-3 to say the move is hard to find. The [data design](chess-data-design.md#labels) has all the rules.
5. **Reasons.** Small detectors each look for one thing: mate, lost material, a double or discovered check, a fork, a pin, a skewer and others. A detector has to return the squares and moves that prove its claim. If it can't, you see the better line without a reason (D-015).
6. **Save.** The scores and lines are stored inside the game, with the engine's version, the search size and the rating used. They sync, so your other device doesn't repeat the work.

**Why count positions and not seconds:** the amount of work stays the same when the device is warm or busy. With one thread for each position, so does the result.

**Is 300,000 enough?** Measured on all 595 moves of eight games Maia-3 played at ratings 800 to 1800, against a search ten times as long:

- 96% of moves got the same label. Among moves that either search marked as a slip, it was 81%, and all but one of the others were a single step apart.
- None of the 69 mistakes and blunders passed as a fine move, and no fine move was called a mistake.
- Even 100,000 agreed on 96%, but the iPhone doesn't need a smaller search.

This compares Stockfish with itself, on games played by a computer, with the last limit still at 15. With 20 the result is the same.

**Time:** about 12 seconds for a 40-move game with ten key moments, on your Mac with four searches side by side, and about 20 on your iPhone. Both are measured.

**How many mistakes get a reason?** On 120 real games at your level, 74% of blunders, 46% of mistakes and 40% of inaccuracies. The others show only the better line (D-034).

**Winning chances** come from Lichess's formula. Stockfish's own estimate describes games between strong engines, where two pawns ahead is as good as won. For people, Lichess puts it at 68%. Its formula was fitted on players above 2300, and at your level it's too sure: a side three pawns ahead scores 63 to 68%, not 75%. The app keeps the formula, because it only has to compare moves with each other. It never calls the figure your chance of winning.

**Accuracy** uses Lichess's method too. It's hidden when either side has fewer than ten moves, because one slip then distorts it.

The review runs only while it's open. If you leave, what's finished stays, and Continue picks up from there.

**Also considered:** one deep pass over every move, which takes far longer for almost the same labels. Adapting another project's detectors, which are made for puzzles and guess where ours must prove.

## Puzzles and your strength estimate

### Puzzle rating

**Choice:** Glicko-1. Each attempt counts as a game against the puzzle, whose rating is known. Your rating also carries an uncertainty. It shrinks as you play and grows when you take a break. You choose where it starts.

| Situation | Change for a puzzle at your level |
|---|---|
| Your first puzzle | 175 points up or down |
| After about 30 puzzles | 15 points |
| Coming back after a year | 53 points |

In a simulation, half of the players who started 300 points off were within about 50 points after 30 puzzles. About one in six was still more than 100 off, measured with the app's own code.

**The next puzzle** is usually 50 to 250 points below your rating, where you should solve between six and eight in ten. Claude found no chess study that settles the best rate, so this is a judgement to adjust once you've used it.

**Attempts are stored, and the rating is worked out from them.** Both devices replay the same attempts in the same order and get the same rating, even if you solved puzzles on both while offline. Each attempt keeps the puzzle's rating at that moment, so a newer collection can't change your past.

**Also considered:** Elo, which is simplest but doesn't know how sure it is. Glicko-2, which Lichess uses. It differs by less than half a point per puzzle and needs more bookkeeping.

### Sessions

- **A session** is ten puzzles and a short summary (A-007).
- **The daily puzzle** comes from a fixed list by the date, so both devices show the same one without internet.
- **Missed puzzles** come back after three days until you solve them, without changing your rating (A-006).
- **Your own missed wins and saves** are found by the review and stored with the winning line. They are unrated (D-012) and sync like everything else.
- **Progress** is worked out from the stored attempts: rating history, results by theme and the days you practised.

### Puzzle collection

150,000 of Lichess's 6.2 million puzzles, in about 29 MB by Claude's estimate. A script picks them by popularity, number of plays and how settled their rating is, spread across ratings and themes. In a made-up collection of that size, finding a puzzle you haven't seen usually took 4 milliseconds.

### Strength estimate

The quiet estimate (D-009) comes from your counted games against the computer, and is shown as a range. On its own it only says how you compare with the app's opponents. Your Chess.com rating ties it to real players, if you enter it (A-017).

## Saving

**Choice** (D-028): SQLite, through the GRDB library. There are two files. One is yours. The other is read-only and ships with the app.

| What | Where it's kept | Syncs |
|---|---|---|
| Games, with clocks, variations and takebacks | Your file | Yes |
| Reviews | Your file | Yes |
| Puzzle attempts, and puzzles from your own games | Your file | Yes |
| Settings | Your file | Yes |
| Your devices' public keys | Keychain | Through iCloud Keychain |
| 150,000 puzzles and the opening names | The app's file | No need |
| Scanning model | A separate download on each device | No |

- The database on the device is the original. The app never waits for iCloud.
- A change is saved completely or not at all, even if the app is closed halfway.
- When a new version needs a different layout, the app copies your file first and then updates it in numbered steps. If that fails, it keeps the old copy and tells you.
- Every record says which format it needs. An older build leaves records alone that it can't read, and asks you to update.
- You can export all your games as a PGN file at any time.

**Also considered:** SwiftData, where the last device to save wins and the app can't step in. sqlite-data, which includes sync, but with a fixed rule for conflicts, 16 packages and open reports of lost data. SQLite without a library, which means more of our own code where mistakes are costly.

## iCloud sync

**Choice** (D-028): our own layer on CKSyncEngine. Apple's part decides when to send and fetch. Ours decides what happens when both devices changed something.

Every version that arrives is merged with the device's own by fixed rules. They work without remembering what both devices last had in common, because a takeback is an event like any other: a longer version of the same game is always the later one. The [data design](chess-data-design.md#conflict-resolution) has the details.

| Data | When both devices changed it |
|---|---|
| Unfinished game | If one continues the other, keep the longer |
| Same moves, but one is finished | Keep the finished one |
| Any other difference in moves or result | Keep both, as separate games |
| Your variations | Both sets are kept |
| Review, stored inside its game | The most complete one from the newest engine |
| Puzzle attempts | They never change, so there's nothing to settle |
| Settings | The latest change to each setting |
| Deleted here, changed there | The changed one stays |

- **Deleting:** iCloud deletes a record without checking whether another device has just changed it. So the app only marks a game as deleted, which goes through the same check as any other change. After 30 days in Recently Deleted (D-033), it removes the contents and keeps a tiny marker.
- **No double copies:** when both versions are kept, the copy's number is worked out from the game and its first different move, so both devices make the same copy. A game between your devices gets its number from the Mac and is stored once.
- **Timing:** Apple says usually a few seconds, without a guarantee. The app also asks iCloud whenever you open it, and every 30 seconds while it's open if nothing was announced (D-056). Apple's sync engine doesn't fetch without an announcement, so for this the app reads iCloud's database itself.
- **Privacy:** the contents go into iCloud's encrypted fields. With Advanced Data Protection on, not even Apple can read them.
- **Signing out of iCloud** leaves your games on the device (A-015). Apple advises removing them, but the device may hold your only copy. With a different account, the app asks before uploading anything.
- **Deleting the app's data in iCloud settings**, or resetting your encrypted data, turns sync off. The app keeps its own copy and asks before uploading again.
- **Two iCloud areas:** Apple gives an app a development area, which one click erases, and a permanent one. Your own builds use the permanent one, which Apple allows. A separate test build tries new layouts in the development area first. The permanent layout can be added to but not changed. So it holds a single general kind of record, and the app decides what goes inside.
- **Optional for everyone else.** One build setting turns on sync and the permissions it needs. It's off in the public code. Your team and iCloud names stay in a file that isn't published.

In 36,000 simulated histories, the rules lost nothing. The rules haven't run in the real iCloud. In milestone 2, about 100 general records went each way through both of Apple's areas and none was lost. iCloud does announce changes to builds started from Xcode: the iPhone was told of 94 in about 100 within 4 seconds, the Mac of only 2.

## Mac against iPhone

**Choice:** Apple's Network framework over a direct, encrypted connection (TLS 1.3). Peer-to-peer Wi-Fi is allowed, so no router or internet is needed.

- **Finding each other:** nothing happens until you first choose to play on your other device. From then on, the iPhone announces itself while its Play tab is open, under a neutral name, and announces again when it returns to the front. The Mac looks for it while the app is open, and connects (D-055). You can invite from either side.
- **Permission:** both systems ask once for access to the local network, at that first use. If you refuse, the Play tab says so and points to the right setting.
- **Who is in charge:** the Mac keeps the official position, clocks and result. Both devices check and save every move.
- **Trust:** each device makes its own key. iCloud Keychain passes the public halves between your devices, so you type nothing. If the other key hasn't arrived, both screens show the same short code once, and you confirm that they match. A device with an unknown key is refused. If the other key or the other device hasn't appeared after a minute, the app uploads its own key again (D-057).
- **Clocks:** your thinking time is measured on the device in your hand, so a slow connection doesn't cost you time.
- **Lost connection:** each device sends a sign of life every two seconds. After six seconds of silence, the clocks stop. Once the devices meet again, they compare the whole game and carry on. The [reference](chess-data-reference.md#11-messages-between-the-mac-and-the-iphone) lists every message.
- **Sleep:** during these games the app keeps the iPhone's screen on and the Mac awake. The side button, another app or closing the MacBook still breaks the connection, because the system then pauses the app. A call can too. The game waits and carries on afterwards.
- **Different versions:** the devices compare versions when they connect. If they can't play together, both say which one to update.

**Measured between your two devices,** over your Wi-Fi and encrypted: connected in 0.03 to 0.13 seconds, and usually 6 milliseconds there and back. **Measured with both ends on your Mac:** 14 milliseconds to connect and get an answer, then 0.12 milliseconds per message. An unknown device was refused. The rules for broken connections held up in 200,000 simulated games. **Measured in milestone 2:** without a network the devices connect when the Mac calls the iPhone, usually 19 to 34 milliseconds there and back. The iPhone calling the Mac never got its address (D-055). A connection made with both already off every network is untested (R-006).

**Also considered:** Multipeer Connectivity, which Apple has deprecated. A shared password, which only works with an older kind of encryption. Playing through iCloud, which needs internet. Letting both devices keep the clocks, which means settling disagreements.

## Interface code

- **SwiftUI** for every screen. AppKit and UIKit only where SwiftUI lacks something, such as two-finger swipes on the Mac.
- **Separate screens** for iPhone and Mac, built from the same board, colours and words. Light and dark follow the system.
- **The board** draws squares, marks and arrows on one canvas. Each piece is its own image, so it can lift, slide and fade.
- **Pieces** are images in several sizes (D-030), made by the project's own drawing program. High contrast needs a second set with outlines.
- **Charts** use Apple's Swift Charts, which also turns the graph into sound for VoiceOver users.
- **Sounds and haptics** have separate switches. Sounds obey the iPhone's silent switch and never stop your music. The Mac's trackpad has its own two haptic patterns.
- **iPhone Duo:** when closed, the board shrinks to leave room for the trays and buttons. It gets no design of its own in 1.0 (A-014).

**Accessibility** is built into each screen from the start, following the [design's requirements](chess-design.md#accessibility-requirements):

- VoiceOver gets its own layer of 64 squares. It announces moves in words and lists the legal ones.
- Voice Control understands square names, and the Mac app works fully from the keyboard.
- Text grows to the largest size. During a game, the ruler and then the captured pieces move under More to make room.
- Reduce Motion, Increase Contrast, Differentiate Without Color and Bold Text each change what's drawn.

**Risk:** in Phase 6, a simple SwiftUI board ran on your iPhone without a late frame. The real screen has more on it, so it's still the first thing to build and measure. The fallback is a Core Animation board behind the same interface.

**Also considered:** SpriteKit or RealityKit, which are game engines that keep redrawing and leave accessibility to us. Separate AppKit and UIKit boards, which means building everything twice.

## Board scanning

D-029 settles how the model arrives. If 1.0 takes too long, scanning still moves to a later version first (D-018).

1. On your first scan, the app shows the size (23 MB) and the model's noncommercial licence. It downloads after you agree.
2. The file comes from its author's page at a fixed version. The app checks its size and fingerprint, unpacks it and prepares it for your device. Apple gives apps no tool for unpacking ZIP files, so that takes a small reader of our own.
3. It then works offline, and you can delete it in Settings.
4. You line up the board in a square frame. This model needs a close crop.
5. You correct any misread squares and set whose move it is, which side White sits on, and castling. A photo can't show these reliably.

- **Privacy:** the photo never leaves the device.
- **Remaining doubt:** the GPL's authors haven't said whether a GPL app may load a noncommercial model this way. Lichess's GPL app downloads a larger model of the same family, from its own server.
- **Untested:** the author has tried this version on a Mac only.
- **Fallback:** a 63 MB version is said to read uncropped photos and work out which side White is on.

## What the two devices share

| Shared | iPhone only | Mac only |
|---|---|---|
| Rules, engines, reviews, puzzles, database, sync, device link, board, sounds, colours, words | Tabs, one-thumb game screen, both orientations, chess clock, camera | Sidebar, windows, menu bar, keyboard shortcuts, trackpad swipes, typed moves |

Both have haptics, with different patterns.

## Outside code, data and licences

| What | Licence | How it reaches you |
|---|---|---|
| Our code, pieces, pins, icon and sounds | GPL v3 or later (D-027) | Public repository |
| Stockfish 19 and its network | GPL v3 or later | In the app, unmodified |
| Maia-3 | AGPL v3 | In the app, converted by a script we publish |
| GRDB 7 | MIT | In the app, at a fixed version |
| Lichess puzzles and opening names | CC0, free for any use | In the app |
| ChessQ V6 Nano, for scanning | PolyForm Noncommercial | Not in the app. Downloaded on your first scan. |

- **GPL and AGPL** each allow combining with the other. Every part keeps its own licence, and Settings lists them all.
- **Maia-3's model page** for this size states no licence for the weights and points to its code repository, which is AGPL v3. We treat the model as AGPL.
- **Large files stay out of the repository**, because GitHub blocks files over 100 MB. A script fetches fixed versions and checks their fingerprints. Anyone building the app runs it once.
- **App size:** about 180 MB. Stockfish's network takes 98.5 MB, Maia-3 46 MB and the puzzles about 29 MB.
- **New libraries** need an entry in the decision log saying why Apple's own tools or a little of our own code won't do.
- **App Store later (R-001):** we can add a permission for our own code, but not for Stockfish or Maia-3. If you ever accept code from someone else, decide on that permission first. Afterwards every contributor would have to agree. Asking the Stockfish team, or offering the Mac app as a direct download, can wait until you plan a release.

## Security and privacy

There is no account, no analytics, no advertising and no server of ours. **What leaves your devices:**

- Your games, reviews, puzzle attempts and settings, to your own private iCloud
- Your devices' public keys, through iCloud Keychain
- Messages to your paired device
- A neutral name that devices nearby can see while the Mac app is open, once you've used two-device play
- The request for the scanning model, if you use scanning
- Whatever your own backups include, such as iCloud Backup or Time Machine

| What could go wrong | What protects you |
|---|---|
| Someone nearby joins or reads your game | Both devices must prove they hold a key the other already trusts, and everything is encrypted |
| Someone interferes while you pair by code | One device commits to a secret number first, so nobody in between can make both screens show the same code |
| A malicious PGN file | Limits on size, nesting and number of games, a parser in memory-safe Swift, and tests with damaged files |
| A bad message from the other device | A size limit, strict decoding, and the rules check every move |
| A damaged or swapped engine network or scanning model | A fixed fingerprint, checked before use |
| A crash inside Stockfish | Every move is already saved |
| The public code reveals your accounts | Team and iCloud names stay in an unpublished file, and the app holds no secrets |

- The Mac app runs in Apple's sandbox. It can use the network, its own folder and the files you pick.
- Camera and local network access are requested when you first use them. Nothing is asked at first start.

## Testing

| Part | How it's tested |
|---|---|
| Rules | Legal moves compared with Stockfish on standard and random positions. PGN and FEN read and written back. Damaged files. |
| Modules | A check that each one uses only what the rule allows |
| Game session | Every event in every state, takebacks, late replies, and clocks run by a fake timer |
| Maia-3 | Must match answers recorded from the original code, on both devices |
| The opponent | Whole games to the end, also from set-up positions. Won games must usually be won. Each style plays the natural version. |
| Stockfish | Known positions, stopping quickly, impossible positions, and a missing, shortened or altered network file |
| Review | A fixed set of games with expected labels, twice, with the same result. A second program checks the proof behind every reason. The share of mistakes that get one is counted. |
| Puzzle rating | The worked example from the method's paper, simulated players, and the same attempts arriving in any order |
| Sync | Two pretend devices and a pretend iCloud that deletes without checking, as the real one does. Random changes and time offline. They must end up equal, with no move lost. |
| Older versions | A database, a sync record and a device link from an older or newer build |
| Device link | A pretend connection that delays, drops and repeats messages, then a real one with a wrong key |
| Screens | Main paths run automatically, with Apple's accessibility audit and the largest text size |
| Speed, memory and battery | Speed and memory on both devices at every milestone, battery and heat by hand before 1.0. The [performance strategy](chess-performance.md) has the limits. |

- The tools are Apple's Swift Testing and XCTest, with no testing libraries.
- Some things need your hands: play between the two devices with Wi-Fi networks off, a locked phone, an incoming call, haptics and sound. Each milestone gets a short checklist for them.
- A feature counts as complete only when its tests and its checklist have passed.

## What has been checked

**On your Mac, in throwaway tests:**

- Stockfish: building, move counts, speed, stopping, memory, several searches sharing one network, repeated runs, impossible positions, and a missing, shortened or altered network file
- Maia-3: conversion, agreement with the original, speed, strength between settings and sizes, and how it finishes won games
- chesskit-swift: moves, PGN and FEN
- The encrypted connection, including refusing an unknown key
- The review's search size, the puzzle lookup and the puzzle rating formula
- In Phase 5: labels and reasons on real games at your level, styles, answers to draw offers, the database layout, and simulations of sync and of the device link
- In Phase 6: whole reviews, memory, the database with GRDB, and a match against the public bots' larger Maia-3

**On your iPhone, in Phase 6:** both engines, whole reviews, memory, heat, battery, a smooth board in SwiftUI, the database with GRDB, and an encrypted link to your Mac over Wi-Fi.

**In milestone 2,** on both devices: a direct connection without a network, general records through iCloud, iCloud Keychain passing the keys, and the memory remedy on the iPhone.

**Not yet:**

- The sync rules in the real iCloud
- A connection made while both devices are off every network
- Our Maia-3 against people
- The scanning model on your board

## Left for later phases

- **Phase 7:** the order of work. The [roadmap](chess-roadmap.md) starts with the riskiest parts: the board on the iPhone, the device link and sync.
