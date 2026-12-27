# Chess app: performance strategy

Status: written on 2026-12-26 for Phase 6. You decided two points yourself. They carry a D number. Everything else was Claude's proposal (A-025 to A-029), which you accepted by starting Phase 7 (D-041). Nothing here authorizes code.

IDs such as D-039 refer to the [decision log](chess-decision-log.md). "Measured" means a throwaway test app on your iPhone 16 and your MacBook Air (M4). The app has been removed from the iPhone. Sources and details are in the [research notes](chess-research-notes.md#phase-6-performance).

## In short

- **Your iPhone is fast enough for the opponents, hints and reviews.** It reviews a 40-move game in 20 seconds. Your Mac needs 12.
- **Playing costs almost nothing beyond the screen.** The phone used 5.2% of its battery an hour during a game, and 5.1% with a board that stood still.
- **Reviews are the one heavy job.** Each uses about 0.3% of the iPhone's battery. After 17 in a row the phone was hot, and a review took 29 seconds instead of 20.
- **The board stayed smooth** on the iPhone, with no late frame in about two minutes of movement. Four searches ran at full power during 45 seconds of that, and in Low Power Mode during another 22.
- **Nearly every target below has a limit.** A milestone isn't finished while one is broken. The exception is iCloud's own speed, which Apple decides.

**What these figures can't show:** the test app has a board, both engines, a database and a link, but none of the real screens. The real app will do more, so the limits leave room.

## The choices at a glance

| Topic | Choice | Instead of | Status |
|---|---|---|---|
| Reviews on the iPhone | Full speed, 20 seconds | A saving mode that takes 65 | Yours, D-039 |
| Screen during your turn | Stays on for five minutes | The phone's own setting | Yours, D-040 |
| Targets | A target and a limit for each point | "As fast as possible" | Accepted, D-041 |
| Searches side by side | Four, on both devices | Six or more | Accepted, D-041 |
| When the iPhone gets hot | Reviews switch to the saving mode | Carrying on at full speed | Yours, D-039 |
| When it gets very hot | Reviews pause | Carrying on until the system steps in | Accepted, D-041 |
| Maia-3 on the iPhone | The same one as on the Mac | The smaller one | Accepted, D-041 |
| Opponents' ratings | Stay as they are | Corrected by the new match | Accepted, D-041 |
| iPhone app in the background | Saves, sends its changes, stops | Finishing reviews there | Accepted, D-041 |
| Checking | A fixed test on both devices at every milestone | Measuring at the end | Accepted, D-041 |

## Targets

**Target** is what the app aims for. **Limit** is where the test fails. For quick things, both count for 95 of 100 tries. For starts and reviews, the middle of five runs has to meet the target, and the slowest the limit.

The measured starts and reviews are single results or ranges from a few runs. All targets apply to your two devices, also without internet, and to a phone that isn't hot. Slower iPhones that run iOS 27 may miss them, and the app is only tested on yours.

### Starting

| What | Target | Limit | Measured, iPhone | Measured, Mac |
|---|---|---|---|---|
| Normal start until the first screen | 0.4 s | 0.6 s | 0.10 s | 0.17 to 0.28 s |
| First start after installing | 1 s | 2 s | 0.53 s | Not measured fairly |
| Opponent ready after the first screen | 0.5 s | 1 s | 0.03 to 0.04 s | 0.02 to 0.03 s |
| The same, first time after installing | 3 s | 5 s | 2.0 s | 1.7 s |
| Back in the app, the board reacts | 0.2 s | 0.5 s | Not measured | Not measured |
| Back in the app, both engines ready again | 0.5 s | 1 s | 0.16 s, at worst 0.38 | 0.14 s, at worst 0.47 |

- Apple advised 0.4 seconds in 2019 and has published no newer figure that Claude found.
- The time runs from the moment the system starts the app. The system's own animation comes on top.
- The first screen never waits for an engine or for iCloud. You can look at your games while Maia-3 loads.
- iOS prepares Maia-3 once and keeps the result. After a system update it may have to do that again.

### Board and movement

| What | Target | Limit | Measured, iPhone | Measured, Mac |
|---|---|---|---|---|
| A dragged piece follows your finger | 50 ms | 70 ms | 45 ms, usually 29 | Not measured |
| Delay from late frames while something moves | 5 ms per second | 10 ms per second | 0 | 0 to 2 |
| The same during a review | 5 ms per second | 10 ms per second | 0 | 3 to 7 |
| Longest time the app doesn't respond | 50 ms | 100 ms | None found | Not measured |
| Any button shows a reaction | 50 ms | 100 ms | No real screens yet | No real screens yet |

- Apple calls up to 10 milliseconds of delay per second good, and says that people may notice a 50 millisecond lag while dragging.
- The dragging figure is an estimate up to the next frame. The display adds a little.
- One of 600 dragging samples took 220 milliseconds. The cause isn't known, so the first milestone with a board looks into it. Its 1,000 samples had none over 100 ms.
- Apple's own tool for late frames recorded the iPhone twice and found none.
- **Your Mac missed one target:** 6.6 milliseconds per second while a piece moved during a review. That was four late frames in ten seconds, with other programs open. The first milestone with a review repeats it.

### Opponents and hints

| What | Target | Limit | Measured, iPhone | Measured, Mac |
|---|---|---|---|---|
| Human-like opponent works out its move | 20 ms | 100 ms | 6 ms | 5 ms |
| Tricky style | 100 ms | 200 ms | 57 ms | 42 ms |
| Answer to a draw offer | 0.2 s | 0.4 s | 0.12 s | 0.12 s |
| Hint, or Find a better move | 0.4 s | 0.8 s | 0.26 s | 0.24 s |
| Three best lines on the analysis board (A-036) | 1 s | 2 s | 0.82 s | 0.69 s |
| Stockfish as an opponent | 3 s | 5 s | 2.7 s | 2.4 s |
| Stopping any search | 10 ms | 50 ms | 0.03 ms | 0.03 ms |

The human-like opponent doesn't move after 6 milliseconds. It waits as described in the [data reference](chess-data-reference.md#13-the-computer-opponent), so that the pause feels natural.

### Reviews

For a game of 40 moves with ten key moments:

| What | Target | Limit | Measured, iPhone | Measured, Mac |
|---|---|---|---|---|
| First point on the graph | 0.5 s | 1 s | 0.34 s | 0.24 s |
| Graph and first labels complete | 10 s, Mac 6 | 15 s, Mac 10 | 7.8 s | 4.6 s |
| Everything finished | 25 s, Mac 15 | 35 s, Mac 20 | 20 s | 12 s |
| Finished in Low Power Mode | 45 s | 60 s | 39 s, with a hot phone | Not measured |
| Finished in the saving mode | 70 s | 90 s | 65 s, with a cool phone | 26 s, with six searches |

- You can go through the game while the review runs.
- The iPhone's figures leave out Maia-3's part of a review. On the Mac it took 0.1 seconds for all 81 positions.
- The real app would use the saving mode on a hot phone, so both slower figures are only a guide.

### Memory

| What | Target | Limit | Measured, iPhone | Measured, Mac |
|---|---|---|---|---|
| First screen | 100 MB | 150 MB | 57 to 63 MB | 83 to 92 MB |
| Playing, only Maia-3 loaded | 150 MB | 200 MB | 79 to 132 MB | 116 MB |
| Playing, with Stockfish ready too | 400 MB | 450 MB | 351 to 383 MB | 213 to 263 MB |
| During a review, with Maia-3 | 600 MB | 700 MB | 500 MB without it, so about 570 | 548 MB |
| Growth over ten reviews | 0 | 20 MB | 1 MB over 17 | 0 to 8 MB over 4 to 7 |
| After leaving the app | 200 MB | 250 MB | 303 to 363 MB, before the remedy | 177 MB, with it |

iOS would have allowed the test app about 3.3 GB. The reason for staying low is different: iOS closes apps in the background when the one in front needs memory. Apple says that using less makes this rarer.

### Processor

| What | Target | Limit | Measured, iPhone | Measured, Mac |
|---|---|---|---|---|
| Board open, nothing happening | 0% | 1% of one core | 0% | 0% |
| Running clock | 1%, with tenths 3% | 2%, with tenths 5% | 0%, with tenths 2% | 0%, with tenths 3% |
| Pieces sliding or being dragged | 15% | 25% | 5 to 11% | 5 to 12% |
| Review | 4 cores | 4.2 cores | 3.6 to 4.0 | 3.3 to 4.0 |

Clocks show whole seconds, and tenths only in the last 20 seconds.

### Battery and heat

| What | Target | Limit | Measured, iPhone |
|---|---|---|---|
| Playing, compared with a board that stands still | 0.5 points an hour more | 1.5 points more | 0.1 points more |
| One review, with the screen | 0.35% of the battery | 0.5% | 0.34%, then 0.31%, and 0.29% when hot |
| Heat after three reviews in a row, starting cool | Normal | Slightly warm | Normal |
| A game between your devices, compared with a still board | 2 points an hour more | 4 points more | Not measured |
| A night in the background | No processor time | 10 seconds in all | Not measured |

- A still board used 5.1% an hour at 42% brightness, almost all of it for the screen. The app can't change that, so the targets count only what it adds.
- On the Mac a review takes about 0.1% of the battery. That's calculated from the processor's own energy figure and the battery's size.
- The three review figures come from one recording of the whole phone, one for each review. A hot phone slows down and so uses a little less for each.
- The saving mode would use about 0.2%. That's calculated, not recorded.
- A share of the battery for the background would be too small to measure against the phone's own use. So the app counts its own processor time.
- **The screen stays on while it's your turn** against the computer, for five minutes after your last touch (D-040). Then the phone may lock as usual. The game is saved, and its clock stops.

### Saving and sync

| What | Target | Limit | Measured, iPhone | Measured, Mac |
|---|---|---|---|---|
| Saving a move | 5 ms | 20 ms at worst | 0.04 ms, at worst 12 | 0.05 ms, at worst 5 |
| Games opens with 20,000 games, with its drawing | 50 ms | 100 ms | 50 ms, at worst 90 | 51 ms, at worst 94 |
| Search in 20,000 games, with its drawing | 50 ms | 100 ms | 38 ms, at worst 42 | 37 ms, at worst 41 |
| 200 games arrive from iCloud and are saved | 0.2 s | 0.5 s | 0.04 s | 0.04 s |
| A finished change is handed to Apple's sync | At once | 1 s | Not measured | Not measured |
| It appears on the other device, both apps open | 30 s | None | Not measured | 2 s announced, 11 s asking every 10 s |

- The Mac's figures for 20,000 games are from a quiet moment. While it was busy with other programs, opening took 121 ms at worst and a search as long.
- Leaving the app with a game open, the game is saved after 1 to 4 ms on both devices.
- The last line has no limit, because Apple decides when to send. Its documentation says "relatively quickly" under good conditions and names no time. The sync milestone measures it on your devices.
- An unfinished game still waits up to a minute, as in the [data design](chess-data-design.md).

### Other everyday steps

| What | Target | Limit | Measured |
|---|---|---|---|
| Opening a saved game with its review | 0.1 s | 0.2 s | Reading it and working out its labels, on the Mac: 0.02 s, at worst 0.03 |
| Stepping to the next move | 50 ms | 100 ms | iPhone 17 ms, at worst 35. Mac 8 ms, at worst 30. With the drawing. |
| Next puzzle | 0.1 s | 0.2 s | After 3,000 puzzles: iPhone 0.08 s, at worst 0.09. Mac 0.08 s. |
| Statistics and rating history | 0.1 s | 0.3 s | After 3,000 puzzles: 7 ms on the iPhone, 5 on the Mac. After 60,000, on the Mac: 100 at most. |
| Importing 1,000 games | 2 s | 5 s | iPhone 0.4 s, Mac 0.3 s |
| Exporting 1,000 games | 2 s | 5 s | iPhone 2.9 s, Mac 2.4 s: over the target, within the limit |
| Reading a board from a photo | 2 s | 5 s | iPhone 2.6 s for the first, if you press before the model is ready. Then 0.04 s. |

Imports and exports show their progress and can be stopped. The files with 20,000 games that the app accepts take correspondingly longer.

### Mac against iPhone

| What | Target | Limit | Measured on your Wi-Fi |
|---|---|---|---|
| Devices find each other | 1 s | 3 s | 0.02 s, once allowed |
| Connect again | 0.5 s | 2 s | 0.03 to 0.13 s |
| A move there and back | 150 ms | 300 ms | 92 ms, usually 6 |

- The slowest answer took 244 milliseconds. Your clock isn't affected, because each device measures its own player's time.
- In a second run, one answer didn't come for 65 seconds, around the time the Mac's test window closed. The exact cause isn't known. It shows why the app needs its own sign of life, which it sends every two seconds, and doesn't wait for the system to notice.
- Without a Wi-Fi network in reach, nothing has been measured.

### Background

| When you leave the iPhone app | Within |
|---|---|
| Searches stop | 0.1 s |
| The position and clocks are saved | 0.1 s |
| Changes are handed to Apple's sync | 1 s |
| Changes are sent, if there's internet | 20 s |
| The engines' memory is given back | 2 s |
| Processor use reaches zero | 5 s |

- When you leave, the app asks iOS for a little more time and tells Apple's sync to send now. So a game you leave on the iPhone can be waiting on the Mac. This is new compared with the data design.
- After that the app does nothing until you open it, except when Apple's sync wakes it for a moment.
- These times are checked with a log the app writes itself.
- Reviews don't run in the background (A-028). They take 20 seconds, so the gain would be small. iOS 27 would also ask for a special permission for Maia-3 and show the progress on the lock screen.
- If you leave while the computer is thinking, it thinks again when you come back. iOS 27 lets apps use the Neural Engine, where Maia-3 runs, in the background only with that permission.
- On the Mac, a review goes on while its window is open, even behind other windows. It stops when you close the window. With nothing to do, a hidden Mac app should use no processor time.

## How the work is divided

![A review on the iPhone over 20 seconds. The screen has its own lane and works only when something moves. Find a better move takes one of the four searches for a quarter of a second. The first pass ends after about 8 seconds, the second after 20, and both results are saved.](chess-work-lanes.svg)

1. **The screen** has one lane of its own. Nothing slow runs there: no search, no file, no database.
2. **The opponent, hints and Find a better move** come before a review. One of its searches then makes room. On the Mac this can also happen when a game is open in another window.
3. **Reviews** use four searches, one for each position.
4. **Saving and sync** use little and run beside the rest.

**Why four searches:** the board was tested with four. In the review test, six finished 10% sooner on the iPhone and used less energy, but needed 682 MB instead of 500. On the Mac, eight finished 12% sooner and needed 881 MB instead of 523. The test kept two sets of searches at once, so the real app should need less. Once the real board exists, six are worth another look.

**How the lanes are built:** with Swift's own concurrency.

- The screen and the running game work on the main thread. Each view watches only the values it shows.
- Stockfish gets threads of its own, because a search blocks its thread until it's done.
- Maia-3, sync and the link each sit behind an actor, which keeps two jobs from changing the same data at once.
- GRDB brings its own queues for the database.

**What stays in memory:** the piece images, the open game, Maia-3 while the app is in front, and Stockfish's network from its first use until you leave the app. Everything else is read again when it's needed, because reading a game takes less than two milliseconds.

**Why the same amount of work on both devices:** then a review gives the same labels on both. The architecture kept a smaller search in reserve for the iPhone. It isn't needed.

| Situation | What the app does |
|---|---|
| Normal | Reviews run at full speed |
| Low Power Mode | The same. The system slows the processor by itself |
| iPhone hot | Reviews change to the saving mode and say so. That took 65 seconds on a cool phone and may take longer on a hot one |
| iPhone very hot | Reviews pause. Playing goes on. Continue picks up from there |

"Hot" and "very hot" are the states iOS reports as "serious" and "critical". In the test, the phone was hot after four and a half minutes of reviews without a break.

## Maia-3 on the iPhone, and the opponents' ratings

**The Mac's Maia-3, with 23 million parameters, suits the iPhone too** (A-027, closes Q-016). It answers in about 6 milliseconds. In 397 of 400 positions its first choice matched the original's, and no single chance was off by more than 0.72 points out of 100. The one with 5 million would save about 50 MB, but plays weaker at higher levels.

**Your opponents are about as strong as the public bots** (closes Q-020). The bots' version has 79 million parameters, ours 23 million. At each level they played 500 games against each other:

| Setting | 600 | 800 | 1000 | 1200 | 1400 | 1600 | 1800 | 2000 | 2200 |
|---|---|---|---|---|---|---|---|---|---|
| Ours, in rating points | +22 | +16 | −18 | −15 | −31 | −13 | −4 | −32 | −44 |

Each figure is uncertain by about 29 points. Together they show ours a little weaker at the top, by about 40 points at 2200, and level at 1000. That's less than the 50 points to which the app rounds its ratings, so they stay as they are.

This doesn't remove the main doubt (R-004). The bots may choose their moves differently, and their ratings on another site don't carry over exactly. Entering your Chess.com rating still helps most.

## Likely bottlenecks

| What could slow the app down | What prevents it | Tested? |
|---|---|---|
| Closed searches keep their memory, up to 270 MB | A small addition gives large blocks straight back to the system. Stockfish's own code stays unchanged | On the Mac: 449 MB fell to 177, at the same speed |
| Stockfish sets the priority of its threads itself | The app starts the threads' work with the priority it wants | Yes, on both devices |
| Loading and checking Stockfish's 98.5 MB network | Not at start, but when a game or review first needs it, away from the screen | 0.12 to 0.25 s |
| Maia-3's first preparation | In the background right after the first screen | 2.0 s, then 0.03 |
| Every score redraws the whole screen | Scores reach the screen at most 20 times a second, and each part watches only its own data | Graph and board, yes |
| SwiftUI waits for a 10-point movement before a drag begins | The app sets that distance to zero | Yes |
| The clock redraws the board | Only the digits change | Yes |
| Piece images are unpacked while something moves | Unpacked once, at the size shown | 18 to 39 ms for all twelve |
| Rebuilding the lists after an update | In the background, with progress | 3.1 s for 20,000 games |
| The first sync of a large collection | In batches of at most 200 records, away from the screen | Only decoding and saving |
| macOS holds back an app that isn't in front | Nothing yet. A single review is over before it happens | Yes: after about a minute of heavy work, reviews took two to four times as long. Telling the system that you started the work didn't help |
| Wi-Fi delays of up to a quarter of a second | Each device measures its own player's time | Delay measured, clocks simulated |

## How it's measured

### The rules

- Only on the real devices, with the version you would install, never in the simulator.
- Battery only without the cable, at a fixed brightness. Apple's tool shows zero while the phone charges.
- Quick things are repeated at least 100 times. Starts and reviews run five times. Smoothness is watched for a minute of movement, also five times.
- The phone starts cool, and nothing else is running on the Mac.
- "Faster" or "optimized" needs a figure from before and one from after.

### When

| When | What | How |
|---|---|---|
| Every change | Things that don't depend on the device's mood: positions searched, database queries per screen, screen updates per second | Automatic tests on the Mac |
| Every change | Speed of rules, PGN and database | Apple's XCTest. It fails when something is 30% slower than the stored figure. Then it runs once more before it counts |
| Every milestone | All limits on this page that already apply | One test run on each device, comparing with the last milestone |
| Every milestone with a new screen | Late frames and pauses | Apple's Instruments |
| The same | Dragging and buttons | You drag and tap for half a minute, and the app logs the time from the touch to the next frame |
| Milestones with sync or the link | Without internet, and catching up afterwards | Flight mode for a while, then a check that both devices agree |
| Before 1.0, and when an engine changes | Battery, heat, an evening of Mac against iPhone | Instruments without a cable, and your hands |
| Before 1.0 | A night in the background | The app's own log, without a connection to Xcode, which would keep the phone awake |

- The limits and all results are kept as a table in the project, so a slow decline shows up too.
- **If a limit is broken,** the cause is fixed first. If that fails, the feature is made simpler. A limit moves only if you agree, and the decision log says why.
- XCTest can't measure battery use, so that part stays manual.
- No measurements leave your devices.

**Also considered:** a permanent test server, which a personal project doesn't need. Collecting figures from other users, which contradicts "no tracking" and says little with few users.

## What has been tested

| Part | iPhone | Mac |
|---|---|---|
| Both engines: speed, memory, energy, accuracy | Yes | Yes |
| Whole reviews | Yes, also hot and in Low Power Mode | Yes |
| Reviews without a break | Seven minutes | Up to two minutes |
| Battery of the whole device | Still board, playing, reviews | Calculated only |
| Smoothness with sliding and dragged pieces | Yes, with Apple's tool too | Yes, own count only |
| Database with GRDB, up to 20,000 games | Yes | Yes |
| Direct link between the two | Yes, on your Wi-Fi | Yes, on your Wi-Fi |
| Memory given back after closing | Problem found, remedy not tried | Remedy works |

**Not tested:** real screens, iCloud, coming back to the app, board scanning, imports, the chess clock, puzzles on the iPhone, a link without Wi-Fi in reach, a game between the devices over a whole evening, a night in the background, and any other device. The battery recordings are short: 43 seconds with a still board, 162 while playing and 47 with reviews.

## Where this differs from earlier documents

1. A review takes 12 seconds on your Mac, as calculated, and 20 on the iPhone.
2. The architecture said that closed engines keep the app's memory figure up. There's now a remedy.
3. The iPhone uses the same search size as the Mac, not a smaller one.
4. The data reference expected Phase 6 to correct the opponents' ratings. The match showed that no correction is needed.
5. The iPhone's screen also stays on while you think in a game against the computer (D-040), not only when your devices play each other.
6. Stockfish isn't loaded at start.
7. When you leave the iPhone app, it asks for time to send its changes. The data design only handed them to Apple's sync.

## Left for later phases

- **Phase 7:** which milestone measures what. The [roadmap](chess-roadmap.md#what-gets-measured-when) now says so.
