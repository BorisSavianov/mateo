# Mateo: product specification

Status: **approved by you on 2026-12-26** (D-049), with the nine proposals. Milestone 1 is finished (D-052).

IDs such as D-046 refer to the [decision log](chess-decision-log.md), F-numbers to the [feature inventory](#4-complete-feature-inventory).

## What you approved

- **Your yes covers** building Mateo 1.0 as described here, in the twelve milestones of the [roadmap](chess-roadmap.md). After each one, Claude stops until you've tried the app and agreed to go on.
- **It also accepted nine small proposals** (A-036 to A-044). They fill gaps that turned up while writing this document, and are listed in [section 21](#proposals-that-your-approval-accepted).
- **It doesn't cover** anything that needs your account, a download or the public: the app's identifier, the list of downloads, the iCloud container and its permanent layout, and publishing the code. Claude asks for each when it's due.
- **If you want changes,** say which. Claude records the change in the decision log and updates this document.

This document stands on its own. Exact rules, fields, colours and formulas are in the documents it links to, and your approval includes them. If two of them disagree, the newest entry in the decision log counts. After that, this document decides what's in the app, and the detailed documents decide the exact rules and figures (A-040).

### Contents

1. [Product vision](#1-product-vision)
2. [Target audience](#2-target-audience)
3. [Product principles](#3-product-principles)
4. [Complete feature inventory](#4-complete-feature-inventory)
5. [Version 1.0 scope](#5-version-10-scope)
6. [Future roadmap](#6-future-roadmap)
7. [User journeys](#7-user-journeys)
8. [UX and design specification](#8-ux-and-design-specification)
9. [Technical architecture](#9-technical-architecture)
10. [Architecture diagrams](#10-architecture-diagrams)
11. [Data models](#11-data-models)
12. [Synchronization strategy](#12-synchronization-strategy)
13. [Chess-engine strategy](#13-chess-engine-strategy)
14. [Puzzle rating system](#14-puzzle-rating-system)
15. [Game review system](#15-game-review-system)
16. [Performance requirements](#16-performance-requirements)
17. [Security and privacy requirements](#17-security-and-privacy-requirements)
18. [Testing strategy](#18-testing-strategy)
19. [Development milestones](#19-development-milestones)
20. [Acceptance criteria](#20-acceptance-criteria)
21. [Known risks and unresolved decisions](#21-known-risks-and-unresolved-decisions)

## 1. Product vision

**Mateo is a beautiful chess app for your Mac and iPhone that plays like a person, explains your games in plain words, and locks nothing away.**

It's named after the friend who got you playing again (D-046). The name also hides "mate", which means both checkmate and friend.

- **It's a personal project with public code.** Success means that you enjoy using it, not sales or market share (D-001).
- **Four strengths work together** (D-002): opponents that feel human, reviews that explain your moves, the finest board on Apple devices, and no limits or purchases.
- **It removes what annoyed you elsewhere** (D-007): bots that don't feel human, clutter and interruptions, limits and paywalls.

**The defining moment:** you lose a game to an opponent that felt like a person. A minute later, the board itself shows you where it slipped away and why.

## 2. Target audience

| Who | What it means for the app |
|---|---|
| You: about 800 to 1200 on Chess.com, playing on the iPhone and studying on the Mac | Every default fits you first (D-005) |
| Improving players from about 800 to 1800 | Wording, depth and labels suit them (D-003) |
| Whoever plays you on your second device | Needs no account and no setup of their own (D-008) |
| Developers who read or build the code | A working app without your accounts, and clear instructions (D-004) |

Not designed for: complete beginners who still learn the rules, and masters who prepare openings.

## 3. Product principles

1. **The board comes first.** A move's label, reason and better line appear on the squares, then in words.
2. **Calm.** No pop-ups over the board, streaks, badges, reminders or confetti (D-006, D-011).
3. **Honest.** The app explains only what it can prove (D-015), says "about" in front of estimates, and admits when something didn't work.
4. **Nothing locked.** No purchases, accounts, advertising or daily limits.
5. **Yours and offline.** Everything works on the device. iCloud is a convenience, never a condition.
6. **One identity, two layouts.** The iPhone is built for a thumb, the Mac for a desk.
7. **Nothing gets lost.** Every move is saved before the reply. If two versions can't be combined, both stay.
8. **Measured, not claimed.** "Fast" and "finished" need figures and tests.
9. **Simple inside.** Two outside code libraries, and a new one only with a reason in the decision log.

**When two of these pull against each other,** the priorities in section 2 of your brief decide: user experience, design, chess, interoperability, performance, reliability, maintainability.

## 4. Complete feature inventory

**M** is the milestone that delivers the feature. **R** is the release.

### In version 1.0

| ID | Feature | M |
|---|---|---|
| | **Computer opponents** | |
| F1 | Choose a rating from about 600 to about 1900 on Chess.com's rapid scale (A-016) | 3 |
| F2 | A natural pace of up to about five seconds, or instant replies (A-008) | 3 |
| F3 | Take back, start again, resign, finish later, several unfinished games (A-003, A-020, A-042) | 3 |
| F4 | Four styles: natural, aggressive, solid, tricky (D-014) | 4 |
| F5 | Choose the opening you want to practise (D-014) | 4 |
| F6 | Stockfish at full strength | 4 |
| F7 | Hints in two steps: which piece, then where | 4 |
| F8 | Draw offers, and a switch that lets the computer resign (D-036) | 4 |
| F9 | A quiet strength estimate and a suggested opponent (D-009) | 10 |
| F10 | Opponents' labels that correct themselves, if you enter your Chess.com rating (A-017) | 7, 10 |
| | **Mac against iPhone** | |
| F11 | Your devices find and trust each other on their own | 11 |
| F12 | Play without internet and without a shared Wi-Fi network | 11 |
| F13 | Going on after a lock, a call, a lost connection or a restart | 11 |
| F14 | The same rules, position and clocks on both, with draw offers and resigning | 11 |
| | **Game review** | |
| F15 | Summary with accuracy for both players, the graph, move counts and the opening (D-016) | 7 |
| F16 | A score for every move, and labels as pins on the board (D-021) | 7 |
| F17 | Key moments, where you look for a better move first | 8 |
| F18 | Proven reasons with numbered squares, for slips and for brilliant and strong moves. Missed chances and the better line. (D-015, A-041) | 8 |
| F19 | How often players at your level find the move | 8 |
| F20 | Your own variations, and the engine's three best lines | 8 |
| | **Puzzles** | |
| F21 | A starting rating you choose, and puzzles that adapt to you | 9 |
| F22 | Sessions of ten, and a daily puzzle (A-007) | 9 |
| F23 | Missed puzzles return after three days (A-006, A-021) | 9 |
| F24 | Wins and saves you missed in your own games become unrated puzzles (D-012) | 9 |
| F25 | Rating history, results by theme and days practised (D-011) | 10 |
| | **Chess basics** | |
| F26 | All rules, and every way a game can end (D-032) | 1 |
| F27 | Moving by pressing, dragging or, on the Mac, typing. Either side at the bottom. | 1, 3 |
| F28 | Clocks and time controls from bullet to classical, custom or none (A-004, A-037) | 3 |
| F29 | Games: every finished or imported game, with search and opening names | 5 |
| F30 | PGN and FEN, in and out (D-017) | 5 |
| F31 | Recently Deleted, for thirty days (D-033) | 5 |
| F32 | An analysis board for any position. A switch shows the engine's score and best lines (D-048). | 5, 8 |
| | **Next to a real board** | |
| F33 | A two-sided chess clock on the iPhone, which pauses when you leave the app (D-010, D-047) | 12 |
| F34 | Scanning a board with the iPhone's camera (D-010, D-029). **The first feature to move to a later version** (D-018). | 12 |
| | **Apple platform** | |
| F35 | iCloud sync of games, reviews, puzzle progress and settings (D-028) | 6 |
| F36 | Everything except sync and one download works offline, and without iCloud | 3, 6 |
| F37 | Mac: windows, menus, shortcuts, trackpad gestures, context menus (A-043) | With each screen |
| F38 | iPhone: one-handed play, both orientations, haptics | With each screen |
| F39 | Light, Dark and high contrast. Sounds made for the app. | 1, 4 |
| F40 | VoiceOver, Voice Control, larger text, reduced motion, and marks that don't rely on colour | With each screen |
| F41 | Settings, with an About page: version, licences and the dedication | 3, R |

### Not in version 1.0

| Feature | Class |
|---|---|
| Patterns across your games | Valuable, after 1.0 |
| Daily puzzle widget, Spotlight, Handoff | Valuable, after 1.0 |
| Two players on one device, Chess.com import by username | Valuable, after 1.0 |
| Friends' devices, online play | Future |
| App Store or TestFlight, iPad layout, more languages | Future |
| Choosing puzzles by theme, and a list of all puzzles you've tried. Your brief asked to consider both. | Valuable, after 1.0 |
| Opening statistics and repertoire training, endgame tablebases | Future |
| Smoother wording from Apple's on-device model | Future |
| Streaks, badges, reminders, notifications | Not planned |
| Reviews in the background on the iPhone | Not planned |
| A rating estimate from one game, named characters, chess variants | Not planned |
| Accounts, leaderboards, social features | Not planned |

The reasons are in the [feature scope](chess-feature-scope.md).

## 5. Version 1.0 scope

**1.0 is F1 to F41, running on your Mac and iPhone, with the code public** (D-004). Only scanning (F34) may be missing (D-018). There is no App Store or TestFlight release.

- **Devices:** iOS 27 and macOS 27, Apple silicon (D-026). Tested on your iPhone 16 and MacBook Air M4.
- **Language:** US English, prepared for more (D-013).
- **Installing:** from Xcode. An installed app opens for 365 days, then you install it again and keep your data.
- **If time runs out,** only F34 moves. Anything else needs your decision.

### Where 1.0 differs from your brief

You approved 1, 2, 3, 5 and 6 with the scope (D-019). You decided 4 later (D-034). You accepted 7 with the architecture (D-031). 8 was new here (A-044).

1. Streaks became a quiet practice history.
2. Notifications and background processing are left out. The brief asked to consider them.
3. Widgets and Spotlight come after 1.0.
4. Positional mistakes show the better line without a reason, because no tested rule could prove one (D-034).
5. Stockfish analyses endgames, without tablebases.
6. Apple's Network framework replaces Multipeer Connectivity, which Apple has deprecated.
7. The opponents' ratings stay estimates. They only improve if you enter your Chess.com rating (A-017).
8. Puzzle categories and a puzzle history, which the brief asked to consider, are left for later. Results by theme are in 1.0.

### Known limits of 1.0

- Opponents' ratings could be up to about 300 points off (R-004).
- There's no opponent below about 600, and none between about 1900 and Stockfish at full strength.
- About a quarter of blunders and more than half of mistakes get no reason, only the better line (R-005).
- About four in ten brilliant and strong moves get no reason either. "Best" moves have only their pin.
- Playing without a shared Wi-Fi network has never been tested. Milestone 2 tries it, and it may need another way.
- Puzzle ratings follow Lichess's scale and won't match your Chess.com puzzle rating.
- Labels sometimes differ from Chess.com's, which doesn't publish its exact rules.
- Reviews on the iPhone run only while the app is open.
- How fast iCloud syncs is up to Apple.
- On the Mac, a piece moved slightly less smoothly than the target while a review ran. It stayed within the limit.

## 6. Future roadmap

Nothing here is planned in detail, and you choose the order after 1.0.

1. **Next:** board scanning if it was moved, then patterns across your games once there are enough reviews.
2. **Then:** the daily puzzle widget, Spotlight, Handoff, two players on one device, Chess.com import by username, puzzles by theme and a puzzle history.
3. **Further away:** friends' devices and online play, an iPad layout, more languages, opening statistics, tablebases.
4. **App Store:** possible only after the licence question is settled (R-001). Stockfish's and Maia-3's licences may conflict with the store's terms.

**What 1.0 already prepares:** all wording is in one list for translation. Records can grow without breaking older versions. Each engine sits behind a small interface and can be replaced.

## 7. User journeys

Each journey is tried from beginning to end on your devices before 1.0.

### J1: The first game

1. You open Mateo for the first time. Play shows a board with the pieces set up. Nothing asks for an account, a permission or your level.
2. You press New game. The strength, style, colour, time and opening already have fair defaults.
3. You press Start game and make your move. The computer thinks for a moment, as a person would.

### J2: A game on the way

1. On the iPhone, Play opens on your unfinished game. One press continues it.
2. Someone calls. The clock stops and the game is saved.
3. Afterwards the board looks as you left it. You go on with one hand.

### J3: Going on at the desk

1. You leave the game on the iPhone. The app sends it to iCloud before it stops.
2. On the Mac, Play shows the same game. You finish it there.
3. If iCloud was slow and both devices played on, both games are kept. The second is marked "Second version".

### J4: Learning from a loss

1. The game ends. The trays show the result, with Review and Play again. Nothing opens by itself.
2. You press Review. The graph grows while Stockfish works. The summary shows accuracy, move counts and the opening.
3. You choose Key moments. The board shows your move with its pin. If the app can prove what was wrong, it says so and numbers the squares.
4. You press Find a better move and try your ideas on the board.
5. You press Show me, and the better line plays.
6. If you missed a clear win or a save, the position waits in Puzzles. That's about three games in ten.

### J5: Ten puzzles

1. The first time, you choose a starting rating. After that, the next position is already on the board.
2. You solve ten. After each one, the rating moves along its ruler, and you see the names of the patterns and the line.
3. A short summary follows. The ones you missed return in three days.

### J6: Your Chess.com games

1. You save your games from Chess.com as a PGN file and open it on the Mac.
2. Mateo asks once which player is you.
3. It adds the games and lists what it couldn't read, by game and move. You choose one and review it.

### J7: Against someone on your other device

1. The first time only, you choose "play on another device" once on each device, and both ask for access to the local network. After that, they find each other whenever both apps are open.
2. On the Mac, you choose time and colours. The invitation appears on the iPhone's Play tab, and your guest accepts.
3. The iPhone gets locked by accident. Both clocks stop. After unlocking, the board opens again by itself.
4. The finished game is on both devices, ready for a review.

### J8: At a real board

1. The iPhone lies beside the board as a chess clock. Each player presses their half.
2. Afterwards you photograph a position. Mateo shows what it recognised, and you correct any wrong square and set whose move it is.
3. The position opens on the analysis board. You think for yourself first, then switch on the engine.

### J9: When something doesn't work

| Situation | What you see |
|---|---|
| No internet | Nothing special. Everything except sync goes on. |
| iCloud full or signed out | One line in Settings and the Mac's sidebar. The games stay on the device. |
| iPhone full | The game goes on, with a line that it isn't being saved |
| Other device out of reach | The clocks stop. You can wait or finish later. |
| A damaged PGN file | "11 of 12 games added. Game 3 has an illegal move at move 14." |
| The app was closed by force | The game is there, up to the last move on the board |

## 8. UX and design specification

The [design document](chess-design.md) has the colours, sizes, durations and 24 drawings. You approved the look (D-020 to D-025).

- **Not drawn yet:** Settings and About, the analysis board, scanning, pairing, importing, Recently Deleted, choosing the starting puzzle rating, and on the Mac New game, Puzzles and Progress. They follow the same rules, and you judge each one in the milestone that builds it.
- **Sentences in the drawings are examples.** The app writes its own only where it can prove them.

| ![Playing on the iPhone: full-width board, the side to move is lit](../design/screens/PhonePlay.webp) | ![A key moment on the iPhone: pin, numbered squares and the reason](../design/screens/PhoneReview.webp) |
|---|---|
| Playing | A key moment |

![A key moment on the Mac: the board with its pin and arrows, the reason beside it, the graph below](../design/screens/MacReview.webp)

### Look

- **A travel chess set in a leather case:** mulberry leather, ivory and plum pieces on brass feet. The board is the only rich thing on screen.
- **Colours:** mulberry for the main buttons, plum and ivory for the pieces, and brass for marks on the board, selections and rulers. There is one board design, in Light, Dark and high contrast (D-023).
- **Type:** Futura for names, clocks and moves. SF Pro for everything you read.
- **Pieces:** ready-made images, modelled for this app (D-030).

### Navigation

| Place | What's there |
|---|---|
| Play | Unfinished games, a new game, your other device, the chess clock (iPhone) |
| Puzzles | The next ten, today's puzzle, your own games, missed ones |
| Games | Every finished or imported game, search, import, scanning (iPhone), the analysis board, Recently Deleted |
| Progress | Puzzle rating, days, themes, strength estimate |

The iPhone has them as four tabs. The Mac has them in the sidebar, with the analysis board and PGN import below. Games, puzzles and reviews fill the screen or window.

### Behaviour

- **Moving:** press a piece and then a square, or drag it. An illegal move puts it back without a message.
- **During a game** on the iPhone, everything you press is below the board, in reach of one thumb.
- **Turn:** the side to move is lit, the other in shade.
- **Reviews:** pins with their own shape and sign, brass arrows, and numbers that link the text to squares. In scores and on the graph, plus means White is ahead (D-022).
- **Motion:** short, never in your way, and replaced by fades with Reduce Motion.
- **Sound and haptics:** quiet, separate switches, never needed to understand anything.
- **States:** the design has texts for the main empty, loading and failed states. The rest are written with their screens.

### New in this specification

| Where | What | Status |
|---|---|---|
| Time controls | The screen offers 3, 10 and 30 minutes. "Other" adds 1 minute, 2+1, 3+2, 5 minutes, 15+10 and 90+30, custom times up to 3 hours with up to 60 seconds a move, and no clock. | Accepted, A-037 |
| New game | Stockfish at full strength is the last stop on the strength ruler. Style and opening can't be chosen there. | Accepted, A-038 |
| Style descriptions | They promise only what was measured, for example "Gives more checks" for aggressive. The sentence on the drawn screen says more than that. | Accepted, A-038 |
| Chess clock | It keeps the screen on while it runs. After a pause, the player whose turn it is presses to go on. At zero both sides stop, and the one that ran out is marked. Its settings offer the times of a new game. Reset asks once while a game is running. | Pausing when you leave: yours, D-047. The rest: accepted, A-039 |
| Unfinished games | Play lists them all. You can delete one without a result. It then waits in Recently Deleted. | Accepted, A-042 |
| Mac windows | You can open more than one window, such as a review beside a game. The same game opens only once. Against the computer, the clock runs while any part of the game can be seen, and stops when the window is closed, minimised or fully covered. | Accepted, A-043 |
| Progress | The strength estimate is a range, not the single number on the drawing | Settled in Phase 5 |
| Analysis board | A switch shows the score and three best lines. It's off each time you open the board. | Yours, D-048 |
| About | "For Mateo, who got me playing again, and who'd sooner sacrifice his queen than his tiramisu." | Yours, D-046. Claude's wording, yours to change |

### Settings

| On both devices | On each device alone |
|---|---|
| Pace, "Computer can resign", your Chess.com rating, your names in imported games | Sound, haptics, high contrast, iCloud, deleting the scanning model |

About is on the same screen.

### Accessibility

Seven requirements from the design apply to every screen: contrast, press areas of at least 44 points on the iPhone, text up to the largest size, VoiceOver, Voice Control and full keyboard use, the system's four display settings, and no information in sound or haptics alone. VoiceOver reads squares as "e5, your knight", announces moves in words and plays the graph as sound.

## 9. Technical architecture

The [architecture](chess-architecture.md) has the alternatives and the reasons.

| Topic | Choice |
|---|---|
| Language and interface | Swift 6 with strict checking, SwiftUI. AppKit and UIKit only where SwiftUI falls short. |
| App | One app for both devices, with separate screens on a shared core |
| Rules | Our own module, tested against Stockfish |
| Game state | One session for each game, changed only through named events |
| Human-like opponent | Maia-3 with 23 million parameters, on Core ML and the Neural Engine |
| Analysis | Stockfish 19, unmodified, one thread for each position |
| Database | SQLite through GRDB, on the device |
| Sync | Our own rules on Apple's CKSyncEngine |
| Mac to iPhone | Apple's Network framework with TLS 1.3 |
| Charts, sound, camera, keys | Swift Charts, AVFoundation, CryptoKit and Security |
| Licence of our code | GPL v3 or later (D-027) |

### Parts

| Part | What it does |
|---|---|
| ChessCore | Positions, legal moves, draws, notation, PGN and FEN |
| GameSession | Runs one game: turns, clocks, takebacks, pace, result |
| Engines | Runs Stockfish and Maia-3, and picks the opponent's move |
| Review | Scores, labels, reasons, summary |
| Training | Puzzle rating, sessions, strength estimate |
| Storage | Database, search, puzzle collection, sync |
| DeviceLink | Finds, trusts and talks to your other device |
| BoardUI | Board, pieces, pins, arrows, graph, sound, haptics |
| App | Screens, menus, camera, settings |

**One rule keeps them separate:** apart from App, a part may use ChessCore and no other. A test enforces it.

### Who works where

- The screen and the running game work on the main thread, where nothing slow may run.
- Stockfish has its own threads. Maia-3, sync and the link each sit behind an actor, which keeps two jobs from changing the same data at once.
- The opponent's moves, hints and Find a better move come before a review, which then gives up one of its searches for a moment.

### Outside code and data

| What | Licence | How it arrives |
|---|---|---|
| Stockfish 19 and its network | GPL v3 or later | In the app |
| Maia-3 | AGPL v3 | In the app |
| GRDB 7 | MIT | In the app |
| Lichess puzzles and opening names | CC0 | In the app |
| ChessQ V6 Nano for scanning | PolyForm Noncommercial | Downloaded at the first scan, never in the app or its code |

The app takes about 180 MB. Large files stay out of the public code. A script fetches them at fixed versions and checks them.

## 10. Architecture diagrams

### The parts and the way of a move

![Every move goes through one game session, which checks it against the rules, shows it and saves it. Reviews and puzzles work from the same storage, which can sync through iCloud.](chess-architecture.svg)

Whether a move comes from you, the computer or your other device, the same session checks, shows and saves it.

### Data on two devices

![Each device keeps its own records and works out what you see from them. iCloud carries changed records between the devices. While they play each other, moves and clocks also travel over a direct link.](chess-data-flow.svg)

Each device has a complete copy. Nothing you do waits for iCloud.

### Work during a review

![A review on the iPhone over 20 seconds. The screen has its own lane and works only when something moves. Find a better move takes one of the four searches for a quarter of a second. The first pass ends after about 8 seconds, the second after 20, and both results are saved.](chess-work-lanes.svg)

The screen has its own lane, so four searches hardly disturb it. On the iPhone, no frame was late. The Mac was slightly over the target, but within the limit, and milestone 7 measures it again.

## 11. Data models

**The app stores what happened, not what follows from it.** Ratings, labels and statistics are worked out from the records, so two devices with the same records show the same thing. The [data reference](chess-data-reference.md) has every field.

| Record | Contents | Typical size |
|---|---|---|
| Game | Players, events, time left after each move, your variations, the review | 1 KB, or 7 KB with a review |
| Day | The puzzles tried on one device on one day, and ratings you entered | 2 KB |
| Settings | Your choices, each with the time it changed | Under 1 KB |

### A game

```text
e2e4 e7e5 d1h5 b8c6 h5f7 e8f7 <2 f1c4 g8f6 h5f7 1-0:checkmate
```

- A move is its two squares. `<2` takes back two half-moves. The end is an event with its reason.
- Nothing is ever removed from the list, so the longer version of the same game is always the later one.
- A finished game never changes. Variations are kept beside it. Playing on from a position starts a new game.
- A review stores scores, lines and Maia-3's chances, together with the engine's version and search size.

### A puzzle attempt

Puzzle, its rating at that moment, solved or not, first wrong move, time taken, and the kind: session, daily, returned or own game. Attempts never change.

### On the device

- **Your database:** the records, and beside them lists, search and statistics that can be rebuilt from the records in seconds.
- **The app's own file:** 150,000 puzzles and the opening names, never changed.
- **Only on this device:** sound, haptics, high contrast, the iCloud switch, the chess clock's times and the open analysis board.
- **New versions:** the database is copied before its layout changes. If that fails, the copy comes back. An older app never opens a newer database.

| Limit | Value |
|---|---|
| One record | 700 KB |
| One imported file | 50 MB, 20,000 games |
| One imported game | 250 KB of text, 2,000 half-moves, 50 levels of variations |

## 12. Synchronization strategy

**Each device's own copy is the original.** iCloud only carries changes (D-028). It uses your private storage, and the contents are encrypted.

| Both devices changed something | Result |
|---|---|
| One played on, the other didn't | The longer game counts |
| Both played on differently, or one finished the game while the other played on | Both are kept, the second as "Second version" |
| Variations | All stay. For the same line, the later change counts. |
| Reviews of one game | The one from the newer engine, or the more complete one |
| Puzzle attempts | All stay |
| Settings | The later change of each setting |
| Deleted here, changed there | The game stays |

- **You're never asked to choose** between versions, and nothing disappears silently.
- **When changes are sent:** finished ones at once. An unfinished game when you leave the app, when it ends, and at most once a minute in between.
- **When changes arrive:** when iCloud announces them, whenever you open the app, and every 30 seconds while it's open if nothing was announced.
- **Deleted games** wait thirty days. Then the contents go and a tiny marker stays, so that a device that was off for months doesn't bring them back.
- **Signed out, full, emptied, or another account:** the device keeps everything, says so in one line, and uploads nothing again without asking.
- **Apple's permanent storage layout can't be changed later** (R-010). So it has one general kind of record, and the app decides what's inside.

**Between your devices, directly:** the Mac keeps the official game. Each device measures the time of its own player, so a slow connection costs nobody time. After six seconds of silence the clocks stop. After every new connection, the devices compare the whole game before the board opens.

**Tested so far:** 18,000 simulated sync histories with two devices, and 200,000 simulated games over the link. None ended with a difference. One kind of loss is possible: a last move that a power cut wiped before the other device had it. Milestone 2 sent general records through the real iCloud and connected the devices without a network. The sync rules haven't run in the real iCloud.

## 13. Chess-engine strategy

**Two engines, two jobs.** Maia-3 plays like a person, because it learned from human games. Stockfish judges positions. Both run on the device.

### How the opponent chooses a move

1. In the opening you chose, it follows the known moves for as long as you do.
2. Maia-3 gives every legal move the chance that a player of that rating would play it.
3. The style shifts the chances among plausible moves.
4. When it's far ahead, it stalemates less often and never repeats a position for the third time (D-037).
5. One move is drawn by those chances. So games vary, and mistakes look human.

**Pace:** 0.7 to 5 seconds, longer when several moves look equally good, and never more than a fortieth of its remaining time. Or instantly.

### What a rating means

The numbers come from public bots that run a larger version of Maia-3 against people on Lichess, converted to Chess.com's rapid scale. In Phase 6, our version played about as well as theirs.

- **They're estimates,** and the app always says "about". At the ends they could be about 300 points off.
- **They get better in one way:** after ten counted games, your results and your Chess.com rating together correct all labels.
- **Games with a hint or takeback don't count.**

### Styles

| Style | What changes | Label |
|---|---|---|
| Natural | Nothing | As measured |
| Aggressive | About 40% more checks | The same |
| Solid | Over 50% more even trades, castles more often | The same |
| Tricky | Prefers moves whose natural reply is a mistake | 50 points higher |

They're mild on purpose. Stronger settings cost strength without changing the play much.

### How much Stockfish searches

| For | Positions searched |
|---|---|
| Review, first pass, and Find a better move | 300,000 each |
| Review, ten or so key moments | 3,000,000 each, three lines |
| Hint | 300,000 |
| Draw offers and resigning | 150,000 |
| Best lines anywhere else, such as the analysis board | 1,000,000, three lines (A-036) |
| Stockfish as the opponent | 3,000,000, or a twentieth of its time |

Counting positions instead of seconds gives the same answer on both devices, warm or cold. The million for best lines took 0.7 seconds on your Mac. The iPhone hasn't been measured.

**Four safety rules:** check the network file before use, send only possible positions, keep memory small, and put your game first.

## 14. Puzzle rating system

**Method:** Glicko-1. Every rated attempt counts as a game against the puzzle, whose rating is known.

- **You choose the start** once, before your first puzzle.
- **Right answers raise the rating, wrong ones lower it,** by more when the result is surprising. A first wrong move counts as a miss, but you can keep trying.
- **It settles down.** A puzzle at your own level moves it by about 175 points at first, and by about 15 after thirty. After a long break it moves faster again.
- **It can't be inflated.** Returned puzzles and those from your own games never count, and each puzzle counts once.
- **Difficulty adapts:** the next puzzle is usually 50 to 250 points below your rating, where you should solve six to eight in ten. No two in a row have the same pattern.
- **The daily puzzle** comes from a fixed list rated 1000 to 1500, the same on both devices, and counts.
- **Both devices agree,** because each replays the same attempts in the same order.

**Collection:** 150,000 of Lichess's puzzles, chosen by popularity, number of plays and settled rating, spread across levels and themes.

**The strength estimate** uses the same method on your counted games against the computer. It appears after ten, as a range of about 110 points each way. In a simulation, the true strength was inside it for seven players in ten.

## 15. Game review system

### How it works

1. **First pass:** Stockfish scores every position. The graph grows, and you can already look around.
2. **Second pass:** about ten key moments get a search ten times deeper.
3. **Your level:** Maia-3 says how likely players at your rating are to find each move.
4. **Labels, reasons and accuracy** are worked out from these figures.
5. **Saved with the game,** so your other device doesn't repeat the work.

### Labels

A move is judged by how much winning chance it loses, out of 100.

| Label | When |
|---|---|
| Inaccuracy, mistake, blunder | Loses 5, 10 or 20 |
| Missed win | The opponent had just slipped, you were clearly winning, and you let it go but stay in the game |
| Opening | A known opening position |
| Best | The best move, clearly better than the next |
| Strong | The same by a wider margin, and fewer than a third at your level find it |
| Brilliant | A sound sacrifice that is clearly the best move, and that fewer than a third find. About once in forty games (D-035). |

Every other good move stays without a pin.

### Reasons

- **A reason appears only if the board proves it.** For a slip, that's a mate allowed or missed, or material lost or missed. For a brilliant or strong move, it's a mate or material that the move wins or saves (A-041). One of 15 patterns is named where it fits.
- **Each reason carries its proof:** the squares and moves, numbered on the board.
- **Otherwise you see the line,** without a guess.
- **On 120 real games at your level,** 74% of blunders, 46% of mistakes and 40% of inaccuracies got a reason. In a separate test of 108 brilliant and strong moves, 62% did.

### Accuracy

Lichess's published method, for both players. It's hidden when either side has fewer than ten moves. There is no rating estimate from a single game (A-009).

## 16. Performance requirements

Each goal has a **target** and a **limit**. A milestone isn't finished while a limit is broken, and a limit moves only if you agree. These are the most important ones. The [performance strategy](chess-performance.md#targets) has all of them and how they're measured.

| What | Target | Limit | Measured so far on the iPhone |
|---|---|---|---|
| Start until the first screen | 0.4 s | 0.6 s | 0.10 s |
| A dragged piece follows your finger | 50 ms | 70 ms | 45 ms |
| Late frames while something moves | 5 ms per second | 10 ms per second | 0 |
| Human-like opponent works out its move | 20 ms | 100 ms | 6 ms |
| Hint | 0.4 s | 0.8 s | 0.26 s |
| Best lines on the analysis board (new, A-036) | 1 s | 2 s | Not measured, Mac 0.7 s |
| Review of a 40-move game | 25 s, Mac 15 | 35 s, Mac 20 | 20 s, Mac 12 |
| Memory while playing, with Maia-3 only | 150 MB | 200 MB | 79 to 132 MB |
| Memory during a review | 600 MB | 700 MB | About 570 MB |
| Memory after leaving the app | 200 MB | 250 MB | 303 to 363 MB, before the remedy |
| Processor with a still board | 0% | 1% of one core | 0% |
| Playing, battery beyond the lit screen | 0.5 points an hour | 1.5 points | 0.1 points |
| One review, battery | 0.35% | 0.5% | About 0.3% |
| Saving a move | 5 ms | 20 ms | 0.04 ms, at worst 12 |
| Search in 20,000 games | 50 ms | 100 ms | Under 1 ms, the first one 22 |
| A change appears on the other device | 30 s | None, Apple decides | 2 s announced, 11 s asking every 10 s |
| A move to the other device and back | 150 ms | 300 ms | 92 ms, usually 6 |

- **Measured** means a throwaway test app without the real screens. The finished app will need more.
- **One limit is broken today:** memory after leaving the app. The remedy works on the Mac and is tried on the iPhone in milestone 2.
- **A hot iPhone** switches reviews to a saving mode. A very hot one pauses them. Playing goes on.
- **After you leave the iPhone app,** it saves, sends its changes, gives memory back and stops.

## 17. Security and privacy requirements

**No account, no analytics, no advertising, no server of ours.** Only this ever leaves a device:

- Your games, reviews, attempts and settings, to your own private iCloud
- Your devices' public keys, through iCloud Keychain
- Moves and clocks, to your paired device
- A neutral name nearby devices can see while the Mac app is open, once you've used two-device play
- The request for the scanning model, at your first scan
- Whatever your own backups include

| Requirement | How it's met |
|---|---|
| Nobody else joins or reads your game | Both devices prove that they hold a trusted key. Everything is encrypted. |
| Pairing can't be faked | If the keys haven't arrived, both screens show the same six digits, and you confirm them |
| Files can't do harm | Limits on size and nesting, a reader in memory-safe Swift, tests with damaged files |
| Messages can't cheat | The rules check every move, also from your other device |
| Engines and models are the real ones | A fixed fingerprint, checked before use |
| A crash costs nothing | Every move is saved first |
| Permissions only when needed | Camera and local network, at first use. The Mac app runs in Apple's sandbox. |
| Photos stay private | Scanning happens on the device |
| The public code reveals nothing about you | Account names stay in an unpublished file. The history is checked before publishing (D-044). |

**What Apple can still see** are the names, sizes and dates of your iCloud records, but not their contents if Advanced Data Protection is on.

**To remove everything:** delete the app on both devices, and its data in your iCloud settings. The keys your devices use to recognise each other may stay in your Keychain. They contain nothing about you or your games. You can export all games as PGN first.

## 18. Testing strategy

| Part | How it's tested |
|---|---|
| Rules | Legal moves compared with Stockfish on standard positions and 100,000 random ones |
| Games | Every event in every state, clocks with a controlled timer, 1,000 automatic games, 200 forced closings |
| Opponent | Recorded answers of the original Maia-3, matches between styles, won positions played out |
| Review | 40 games four times with the same result. 120 real games against a separate program. A second program checks every proof. |
| Ratings | The worked example of the method's paper, simulated players, attempts in any order |
| Sync and link | Simulations with lost answers, crashes and wrong clocks, then the real iCloud and both devices |
| Files | Damaged and hostile PGN, your own Chess.com file, 20,000 games |
| Screens | Main paths run automatically, with Apple's accessibility check and the largest text size |
| Speed, memory, battery | A fixed test on both devices at every milestone. Battery and heat by hand. |
| Older versions | Databases, records and links from earlier builds |

- **Real devices first.** The simulator is only for screens you don't own.
- **Your hands are needed** for calls, a locked phone, haptics, sound, and play without a Wi-Fi network. Each milestone has a short list.
- **A found mistake gets a test** before it's repaired.
- **A second opinion** comes from the [test programs of the planning phases](../experiments/README.md), which were written separately from the app.

## 19. Development milestones

![Twelve milestones in six pairs, then the release: the board and the uncertain parts, playing the computer, your games and iCloud, reviews, puzzles and progress, and finally Mac against iPhone and the real-board extras.](chess-roadmap.svg)

| # | Milestone | What you can do then |
|---|---|---|
| 1 | The board | Move pieces by the rules on both devices |
| 2 | The three uncertain parts | Move on one device and see it on the other |
| 3 | A whole game | Play the computer, leave, and come back |
| 4 | The complete opponent | Choose style and opening, ask for hints, hear the board |
| 5 | Your games | Search, import, export, set up positions |
| 6 | iCloud | Start on the iPhone, go on with the Mac |
| 7 | Reviews: what happened | See accuracy, labels and the graph |
| 8 | Reviews: why | Get reasons, and look for better moves |
| 9 | Puzzles | Train at your level, also with your own games |
| 10 | Progress | See ratings and themes, get a fair opponent |
| 11 | Mac against iPhone | Play a person on your other device |
| 12 | Real-board extras | Use the chess clock, scan a board |
| 1.0 | Release | Use the finished app, with public code |

- **Milestone 2 can change the plan.** If the direct connection, iCloud or the memory remedy fails, you decide what follows before milestone 3.
- **From milestone 3 on, your games are kept.**
- **Time:** about 30 to 60 hours of Claude's work, without waiting. That's a rough guess, corrected after milestone 2.

The [roadmap](chess-roadmap.md) has each milestone's tasks, risks, tests and what Claude needs from you.

## 20. Acceptance criteria

### For every feature

A feature is accepted only when all of this is true. It combines your brief's definition of done with the roadmap's five conditions (A-034).

1. **Correct:** its automatic tests pass, and so do all earlier ones.
2. **Fast and efficient:** it breaks no limit on either device.
3. **Polished:** it matches the design in Light and Dark, with its movements and its empty and error states.
4. **Accessible:** it meets all seven requirements, and fits the smallest screens.
5. **Integrated:** it works offline, survives being interrupted, and syncs if its data should.
6. **Tried by you:** you went through its short list on both devices and said yes.
7. **Written down:** the documents match it, and its limits are listed.

### For the parts

This is the short form. The "Complete when" lists in the [roadmap](chess-roadmap.md) apply in full, with the exceptions they allow.

| Features | Accepted when |
|---|---|
| F26, F27 Rules and board | Legal moves match Stockfish's in every tested position. You name 24 marked pieces after two seconds each. None of 1,000 drags takes over 100 ms because of the app. |
| F1 to F3, F28 A whole game | 1,000 automatic games end with the right result. With a controlled timer, every time control gives the calculated times after moves, added seconds, takebacks and leaving the app. The pace follows its rule, and instant replies add no wait. Taking back, starting again, resigning and finishing later each leave the expected record. From won positions at the 800 setting, the computer wins at least 68 of 100 and stalemates in at most 9. None of 200 forced closings loses a move. |
| F4 to F8 Opponent | In 500 games at each of three strengths, aggressive and solid score within 50 points of natural, and tricky within 50 of its extra 50. Aggressive gives at least 25% more checks, solid makes at least 30% more even trades. The computer follows the chosen opening for as long as you do. Stockfish searches as much as section 13 says. A hint shows the right piece, then the right square. Draw offers follow their rule in fixed positions. The computer would have saved fewer than 30 of 300 games it resigns. |
| F9, F10, F25 Progress | For at least 650 of 1,000 simulated players, the range after ten games holds the true strength, and it's at most 120 points each way. Ratings, themes, days and corrected labels match a separate calculation, on both devices. |
| F11 to F14 Two devices | 200,000 simulated games end the same on both sides. A real game survives a lock, a call and another room. An hour without a Wi-Fi network works. An unknown device is refused. |
| F15, F16 Review | 40 games get the same labels in four runs on two devices. For 120 real games, labels and accuracy match the separate program. |
| F17 to F20 Reasons | Key moments and right answers match in games with a known review. The share of players who find a move is the one Maia-3 gave. Variations survive a restart and sync. A second program finds no false proof in at least 1,000 slips and 100 good moves, and neither do you. In the 120 games, the same slips are explained as in the separate program. |
| F21 to F24 Puzzles | The rating matches the paper's example. All 150,000 solutions are legal. After 30 puzzles, half of the simulated players who began 300 points off are within 60 of their true strength, and at most 1 in 5 is more than 100 off (D-059). On a set date, both devices show the same daily puzzle. A missed puzzle returns on the third day, not before, and leaves once solved. Games with a known review give the expected puzzles. Those and returned ones leave the rating alone. |
| F29 to F31 Games and files | Your Chess.com file gives the same games, moves, clocks and results as another program reads from it. Importing twice adds nothing. All games exported and read into an empty app are the same, and so is a position copied as FEN. No damaged file crashes the app or changes a game. A deleted game comes back complete. |
| F32 Analysis board | Every possible position can be set up, and impossible ones are refused with a reason. The engine shows nothing until you switch it on. |
| F33 Chess clock | After an hour with 200 presses, added seconds and a pause, both times are less than 0.1 s off. Leaving the app stops both, and so does reaching zero. |
| F34 Scanning | In 16 of 20 photos of your board, at most three squares need correcting. Otherwise you decide whether it's in 1.0. |
| F35, F36 iCloud and offline | 18,000 simulated histories lose nothing. After 100 real changes, 20 of them made on both devices offline, both hold the same records. A build without iCloud passes every other test. |
| F37 to F41 Platform | You can play, review and solve puzzles with VoiceOver, and on the Mac with the keyboard alone. Every action is in the menu bar. The licence list is complete. |

### For the release

- All tests and limits pass once more on both devices.
- Journeys J1 to J9 work from beginning to end, J8 without its photo if scanning was moved.
- You've used Mateo as your normal chess app for a week, without a crash or a lost move (A-035).
- A fresh copy of the code builds and runs without your accounts.
- You've said yes to publishing.

## 21. Known risks and unresolved decisions

### Risks

| Risk | What happens if it comes true | What's done about it |
|---|---|---|
| No direct connection without a Wi-Fi network (R-006) | F12 needs another way, such as the iPhone's hotspot, or your decision | Tried in milestone 2: it works when the Mac calls the iPhone (D-055) |
| iCloud behaves differently from the simulation (R-011) | Changes arrive late | Tried in milestone 2. The app also asks when opened, and every 30 seconds while open (D-056). |
| Stockfish's memory isn't given back on the iPhone (R-003) | iOS closes the app more often in the background | Tried in milestone 2 |
| Modelled pieces are hard to tell apart (R-007) | Sharper outlines | Tested with you in milestone 1 |
| Ratings are far off (R-004) | Opponents feel too strong or weak | "About", and your Chess.com rating |
| Many moves get no reason (R-005) | Reviews feel incomplete | Accepted by you (D-034) |
| Stockfish crashes (R-008) | The app closes | Moves and reviews are saved as they go |
| Scanning reads your board badly | F34 moves | Tried with your photos before screens are built |
| iCloud's layout and container are permanent (R-010, R-012) | A mistake stays | One general record, a neutral name, your yes first |
| Apple moves on from Core ML (R-009) | Maia-3 needs a new home | It sits behind one small interface |
| Many sessions, no memory between them (R-013) | Details get lost | Everything needed is kept in the project |
| App Store terms and the GPL (R-001) | No store release | Not needed for 1.0 |

### Proposals that your approval accepted

| ID | Proposal |
|---|---|
| A-036 | Where no lines are stored, the engine's three best lines come from a search of 1,000,000 positions, with a limit of 2 seconds |
| A-037 | The time controls listed in [section 8](#new-in-this-specification) |
| A-038 | Stockfish is the last stop on the strength ruler. Style descriptions promise only what was measured. |
| A-039 | How the chess clock behaves after a pause, at zero and when reset, as in [section 8](#new-in-this-specification) |
| A-040 | If documents disagree, the newest decision counts. After that, this specification decides what's in the app, and the detailed documents decide exact rules and figures. |
| A-041 | Brilliant and strong moves get a reason by the same proof as slips. Without this, the app would explain only bad moves, although your brief asks for both. |
| A-042 | An unfinished game can be deleted without a result |
| A-043 | Several windows on the Mac, each game only once, and the clock runs while the game can be seen |
| A-044 | Choosing puzzles by theme and a puzzle history come after 1.0. Your attempts are kept from the start, so a history can show them later. |

### Still open

**No open question blocks the start.** These points can only be settled while building:

| What | When |
|---|---|
| Whether the three uncertain parts work as planned | Milestone 2 |
| Whether the pace, the styles and the sounds feel right | Milestones 3 and 4 |
| Whether six searches are better than four | Milestone 7 |
| Whether scanning is in 1.0 | Milestone 12 |
| Where the project folder is and where its private copy is kept | Before milestone 1 |

### Decisions, assumptions and questions

The [decision log](chess-decision-log.md) keeps them apart. It has 51 decisions of yours and 44 assumptions that you've accepted or left standing. Every important decision has its alternatives and its reason.

### All documents

| Document | What it settles |
|---|---|
| [Feature scope](chess-feature-scope.md) | What's in 1.0 and why |
| [Design](chess-design.md) | Look, screens, behaviour, accessibility |
| [Architecture](chess-architecture.md) | Technical choices and their alternatives |
| [Data design](chess-data-design.md) and [data reference](chess-data-reference.md) | Data, sync, exact rules and formulas |
| [Performance strategy](chess-performance.md) | Every target and limit |
| [Roadmap](chess-roadmap.md) | Milestones |
| [Decision log](chess-decision-log.md) | Decisions, assumptions, risks |
| [Research notes](chess-research-notes.md) | Sources and measurements |
