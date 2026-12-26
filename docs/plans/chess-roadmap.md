# Chess app: roadmap

Status: written on 2026-12-26 for Phase 7. You decided three points yourself. They carry a D number. Everything else was Claude's proposal (A-030 to A-035), which you accepted by starting Phase 8 (D-045). Nothing here authorizes code: that takes your explicit approval of the final specification.

IDs such as D-042 refer to the [decision log](chess-decision-log.md). "Limits" are the ones in the [performance strategy](chess-performance.md#targets).

## In short

- **Twelve milestones, then the release.** Each ends with an app that runs on your Mac and your iPhone, and that you try before the next one starts.
- **The board comes first,** because everything else sits on it.
- **The three least certain parts come second:** a direct connection without a Wi-Fi network, iCloud, and Stockfish's memory on the iPhone. If one fails, you hear it before anything depends on it.
- **Then your order:** playing the computer, your games with iCloud, reviews, puzzles, and Mac against iPhone.
- **Scanning a board comes last,** so it can move to a later version without holding up the rest (D-018).
- **From milestone 3 on, your games are kept.** You can start playing for real while the rest is being built.

![Twelve milestones in six pairs, then the release: the board and the uncertain parts, playing the computer, your games and iCloud, reviews, puzzles and progress, and finally Mac against iPhone and the real-board extras.](chess-roadmap.svg)

## The choices at a glance

| Topic | Choice | Instead of | Status |
|---|---|---|---|
| Order of the big parts | Reviews, puzzles, Mac against iPhone | Puzzles or device play first | Yours, D-042 |
| Your checks | After every milestone | At four larger points | Yours, D-043 |
| Public code | At 1.0 | From the first day | Yours, D-044 |
| Milestones | Twelve and the release, as below | Fewer and larger ones | Accepted, D-045 |
| Uncertain parts | Tried in milestone 2 | When their feature is due | Accepted, D-045 |
| Your games | Kept from milestone 3 on | Test data until 1.0 | Accepted, D-045 |
| Internal names | Don't contain the app's name | Named after the app | Accepted, D-045 |
| Finishing a milestone | Five conditions, without exceptions | "Mostly done" | Accepted, D-045 |
| Before 1.0 | A week of ordinary use | Release straight after the last test | Accepted, D-045 |

## Why this order

1. **Foundations before features.** Rules and board come before the opponent, the opponent before the reviews, and the reviews before the puzzles made from your games.
2. **Doubts before effort.** Sync and the direct connection have been simulated or tried in part, but never in full. Testing them early costs little. A failure found at the end would mean rebuilding finished features.
3. **Sync before reviews and puzzles.** Both add to records that already sync. So the most delicate code is built once, while the app is still small.
4. **The opponent early,** because that's the part to get right first (D-007).

**Also considered:**

- **One device first, then the other.** You'd get a complete Mac app sooner, but sync and the direct connection need both devices from the start.
- **All foundations first, then all screens.** It looks tidy, but you'd have nothing to try for a long time.
- **Sync at the end.** Every feature would first be built without it and then changed.

## Rules for every milestone

### When it's finished

A milestone is finished only when all five are true (A-034):

1. **Tests:** all automatic tests pass, including those of earlier milestones. Every new screen adds its own, with Apple's accessibility check and the largest text size.
2. **Limits:** none that already applies is broken, on either device.
3. **Your check:** you've gone through the short list on both devices and said yes.
4. **Every new screen is complete:**
   - It meets all seven [accessibility requirements](chess-design.md#accessibility-requirements), in Light and Dark.
   - It moves as the [design](chess-design.md#motion) describes, and shows its empty and error states.
   - It fits the smallest iPhone, the closed iPhone Duo, both orientations and the smallest Mac window. Devices you don't own are checked in the simulator.
5. **Written down:** the documents match the app, and known limits are listed.

If something isn't done, the report says so and the milestone stays open.

### How the work goes

- **You see progress, not promises.** Each milestone ends with a short report: what works, what was measured, what's still wrong.
- **Nothing half-built is on show.** A tab or button appears once its feature works.
- **Undrawn screens come first as a picture.** That covers the additions from Phase 5, the largest text sizes and the iPhone Duo.
- **A found mistake gets a test** that fails before the repair and passes after it. Repairs come before new features.
- **Tests never touch your games.** They use a second version of the app with its own data, next to yours.
- **Both devices get every milestone,** so they never run versions that differ for long.
- **Every finished milestone is marked in the project's history,** so there's always a working version to return to.

### If something takes too long

Board scanning moves to a later version first (D-018). Nothing else is dropped, simplified or moved unless you decide it.

## The milestones

| # | Milestone | What you can do then | Needs | Size |
|---|---|---|---|---|
| 1 | The board | Move pieces by the rules on both devices | Approval | Large |
| 2 | The three uncertain parts | Move on one device and see it on the other | 1 | Medium |
| 3 | A whole game | Play the computer, leave, and come back | 1, 2 | Large |
| 4 | The complete opponent | Choose style and opening, ask for hints, hear the board | 2, 3 | Medium |
| 5 | Your games | Search, import, export, set up positions | 3 | Medium |
| 6 | iCloud | Start on the iPhone, go on with the Mac | 2, 3, 5 | Medium |
| 7 | Reviews: what happened | See accuracy, labels and the graph for any game | 2, 3, 5, 6 | Large |
| 8 | Reviews: why | Get reasons, and look for better moves yourself | 7 | Medium |
| 9 | Puzzles | Train at your level, also with your own games | 5, 6, 8 | Medium |
| 10 | Progress | See ratings and themes, get a fair opponent | 4, 6, 9 | Small |
| 11 | Mac against iPhone | Play a person on your other device | 2, 3, 5, 6 | Medium |
| 12 | Real-board extras | Use the chess clock, scan a board | 3, 5 | Medium |
| 1.0 | Release | Use the finished app, with public code | All | Medium |

### How long it takes

**About 30 to 60 hours of Claude's working time in all.** This is a rough guess:

- Small means 1 to 2 hours, medium 2 to 4, large 4 to 7.
- The only measured basis is Phase 6. A throwaway test app with both engines, a database and a link took about an hour, from the first file to the last measurement. A real milestone has several times as much code, plus tests and finished screens.
- It leaves out waiting: for your checks, for Apple's services, and when your Claude usage limit is reached. So the calendar time depends mostly on you and that limit.
- After milestone 2, Claude compares the guess with the facts and corrects it.

**Your time:** 10 to 20 minutes for most checks, about half an hour for milestones 2 and 11, and more before the release.

### Milestone 1: The board

**Objective:** a board that feels right in your hand and never allows a wrong move.

**Features**

- All rules of chess, including castling, en passant, promotion, and every draw in your brief
- Move by pressing or dragging, for both sides. Marks for possible squares, the last move, check and checkmate.
- The movements from the design: lifting, sliding, capturing, and the king tipping over at checkmate
- Turning the board, Light, Dark and high contrast, haptics
- The app's icon, which you see as a picture first

**Technical tasks**

- Set up the project with its nine parts and its private repository, and a check that keeps the parts separate
- Set up two versions of the app: yours, and one for tests with its own identifier and data
- Keep account names in a file that isn't published. Build once without it, as a stranger would.
- Write a script that fetches the large files at fixed versions and checks that nobody has altered them
- Write the rules: positions, legal moves, draws, notation and FEN
- Build the board with the approved pieces, and a layer that VoiceOver and Voice Control can read
- Set up the automatic screen tests and the fixed performance test, which has to run on both devices (A-029)

**Dependencies:** your approval of the final specification, and your yes to the app's identifier.

**Risks**

- The modelled pieces are hard to tell apart at real size (R-007). Then their outlines get sharper before anything else is built.
- The real board isn't smooth enough. Then it's drawn with another of Apple's tools, Core Animation, without changing the rest of the app.
- One dragging sample in Phase 6 took 220 milliseconds, for an unknown reason. This milestone looks for it.

**Testing**

- Legal moves compared with Stockfish, on the standard positions and on 100,000 random ones. It runs only in the tests here, not in the app.
- Every kind of draw and every way a game can end. FEN read and written back.
- Limits for starting, dragging, smoothness, pauses, buttons, memory, and processor use with the board still and moving
- **Your check:** drag and press with one thumb, in Light and in Dark. Then look at 24 positions for two seconds each and name the marked piece. Every kind of piece appears in both colours, on light and dark squares.

**Complete when**

- The legal moves match in every position.
- You name all 24 marked pieces. If you miss one, it comes back three times among others, and you get it right each time.
- None of 1,000 drag samples takes longer than 100 milliseconds, unless a recording shows that the cause lies outside the app.

### Milestone 2: The three uncertain parts

**Objective:** a measured answer to three questions, before anything is built on them.

1. Do your devices connect directly when there's no Wi-Fi network?
2. Does iCloud carry records between them, how fast, and does it announce changes to an app installed from Xcode?
3. Does the iPhone get Stockfish's memory back?

**Features:** the board from milestone 1 follows along on the other device, once over the direct link and once through iCloud. This is a test screen, and it won't be in the finished app.

**Technical tasks**

- Connect the devices with encryption, and let iCloud Keychain pass on their keys. Whether it does has never been tried.
- Send general, encrypted records through iCloud, first in Apple's development area
- Then make the layout permanent and repeat the test there, because your real app will use that area. The trial records are deleted afterwards.
- Include Stockfish with its four safety rules, and try the memory remedy on the iPhone
- Build the switch that leaves iCloud out for everyone who has no developer account

**Dependencies:** milestone 1, and two permissions from you:

- The app's iCloud container. You see its name first, because Apple never lets one be deleted (R-012).
- Making the layout permanent. It can be extended later but never changed (R-010). It has a single general kind of record, so it shouldn't need to change.

**Risks**

| If this fails | Then |
|---|---|
| Direct connection without a network | The Mac joins the iPhone's Personal Hotspot, which would have to be tested too. You decide whether that's good enough. |
| Keys through iCloud Keychain | The six-digit code, planned for milestone 11, is built now. You confirm it once. |
| iCloud announces changes late or not at all | The app asks iCloud when you open it, and now and then while it's open |
| Memory remedy | Claude looks for another way. If there's none, you decide whether the limit moves. |

**Testing**

- 200 moves over the link, with a Wi-Fi network and without. An unknown key must be refused.
- 100 changes through iCloud in each direction, in both of Apple's areas
- Link and sync at the same time, which has never been tested
- Opening and closing Stockfish ten times on the iPhone
- **Your check,** about half an hour:
  - Lock the iPhone, take a call, go to the next room, and use flight mode for a minute.
  - Leave Wi-Fi switched on, but disconnect both devices from every network for a few minutes. The connection needs the Wi-Fi radio. Claude is offline during that time too, so the test runs by itself and writes down its result.

**Complete when**

- Each question has a measured answer in the decision log.
- You've decided on every change to the plan that follows from the answers.

### Milestone 3: A whole game

**Objective:** you can play the computer from the first move to the result, and nothing you do loses the game.

**Features**

- New game: strength, colour and time, from bullet to classical, custom or none
- The human-like opponent in its natural style, at a natural pace or instantly
- The full game screen: on the iPhone upright and sideways, on the Mac with move list, shortcuts and typed moves
- Clocks, takebacks, resigning, starting again, finishing later, and several unfinished games
- Screen on for five minutes during your turn (D-040)
- A first Settings screen: pace, haptics, high contrast
- The light that changes sides, and the board that grows out of the Play screen

**Technical tasks**

- Write the part that runs a game, with a timer that tests can control
- Set up the database in its final format, including everything sync needs later. Copy it before every change of layout.
- Keep the game going when the device is full, and offer the last copy if the database is damaged
- Convert Maia-3 with a published script and run it on the Neural Engine
- When the computer is far ahead, make stalemates rarer and repetitions impossible (D-037)
- Build the list of opening names, which goes into the app's own file
- Save, stop and give back memory when you leave the app (A-028). Sending to iCloud follows in milestone 6.

**Dependencies:** milestone 1, and the answers from milestone 2, above all the one about memory.

**Risks**

- The game screen has far more on it than the test app had, so it could get slower.
- A mistake in the database format would affect all later games. So the format follows the [data reference](chess-data-reference.md) from the first day, and its test values are checked.
- The natural pace hasn't been tried by a person.

**Testing**

- Every event in every state, late replies, and clocks run by the test's own timer
- Maia-3 against answers recorded from the original, on both devices
- 1,000 automatic games to the end, and 1,000 more from positions that are won for the computer
- The app closed by force at 200 random moments, a full device and a damaged database
- Limits for the opponent, saving, clocks, memory while playing, leaving and coming back
- **Your check:** play one short game on each device. Lock the phone in the middle, and take a call. Does the pace feel right?

**Complete when**

- All 1,000 games end with a legal and correct result.
- From the won positions, at the 800 setting, the computer wins at least 68 of 100 games and stalemates in at most 9. In Phase 5 it was 73 and 7. It never repeats a position for the third time.
- No forced close loses a move that was on the board.
- With the test's own timer, every time control gives the calculated times after moves, added seconds, takebacks and leaving the app.
- The pace follows its rule, and instant replies add no wait. Taking back, starting again, resigning and finishing later each leave the expected record.
- On each device, you've left a game, come back and finished it.

**From here on, your games are kept.** Until milestone 6 they stay on the device where you played them.

### Milestone 4: The complete opponent

**Objective:** an opponent you can shape, and a board you can hear.

**Features**

- Aggressive, solid and tricky styles, and an opening to practise against
- Stockfish at full strength
- Hints in two steps, draw offers, and the switch that lets the computer resign
- Sounds, with their own switch

**Technical tasks**

- Add the styles and the rules for draws and resigning
- Give your game priority over any other search
- Make the sounds, with several variations each

**Dependencies:** milestone 3. Stockfish from milestone 2.

**Risks**

- The styles are mild on purpose, so you may not feel them. Then their strength is a choice for you: a clearer style or a more accurate rating.
- Sounds are a matter of taste. You hear them before they're built in.
- The rating labels stay rough until milestone 10 (R-004).

**Testing**

- Each style against the natural version at three strengths, 500 games each. The labels are set before: no difference, and 50 points more for tricky, as measured in Phase 5.
- Draw offers against the real ones from Phase 5
- The resign rule, which has never been tested: 300 games played on from the point where the computer would give up. The human-like opponent plays both sides at your level.
- An impossible position, and a missing or altered network file
- Limits for hints, draw offers, the tricky style and Stockfish as an opponent
- **Your check:** a few quick games with different styles, one hint, one draw offer, and every sound once

**Complete when**

- At each strength, every style plays within 50 points of its label: the same as natural, and 50 points more for tricky.
- The computer follows the chosen opening for as long as you do. Hints, draw answers and the size of Stockfish's search match their rules in fixed positions.
- Aggressive gives at least 25% more checks than natural, and solid makes at least 30% more even trades. Phase 5 measured about 40% and over 50%.
- The computer saves fewer than 30 of the 300 games it would have resigned. If it saves more, the rule gets stricter.
- You like the sounds.

### Milestone 5: Your games

**Objective:** every game you've played, also on Chess.com, is easy to find and safe.

**Features**

- Games, with search, result, date and opening. Stepping through any game.
- PGN import and export, also of everything at once. FEN copied and pasted.
- "Which player are you?" at the first import, and "I played White" or "I played Black" in a game's menu
- Recently Deleted for thirty days (D-033)
- The analysis board: set up a position, play both sides, add it to Games. The engine's switch follows in milestone 8.

**Technical tasks**

- Write the PGN reader and writer, with limits on size and nesting
- Build the search and the lists, which can be rebuilt from the records
- Recognise the same game when it's imported twice

**Dependencies:** milestone 3.

**Risks**

- PGN files from other programs break the rules in many ways. The reader keeps what it can and says what it couldn't read.
- Very large collections could slow the list down.

**Testing**

- Real files from Chess.com and Lichess, and damaged and hostile ones
- Files read, written and read again without a difference
- Your own Chess.com file, compared with what another program reads from it
- A collection of 20,000 games
- Limits for the list, search, stepping, import and export
- **Your check:** import your own games from Chess.com, find one, delete it and bring it back

**Complete when**

- For your own Chess.com file, the number of games and every move, clock and result match the other program's. Any difference is listed and explained.
- No damaged file crashes the app or changes an existing game.
- Importing a file twice adds nothing.
- All games exported and read into an empty app are the same, and so is a position copied as FEN.
- A deleted game comes back complete, also an unfinished one (A-042).

### Milestone 6: iCloud

**Objective:** both devices show the same games, and no move ever disappears.

**Features**

- Games, unfinished games and settings sync. Reviews and puzzles join by themselves in milestones 7 and 9.
- "Continued on your iPhone", and second versions when both devices played on
- The iCloud switch, and clear messages when iCloud is full, signed out or emptied

**Technical tasks**

- Write the merging rules for all three kinds of record, also for practice days, which only appear in milestone 9
- Handle every answer Apple's sync can give, as listed in the data reference
- Send changes when you leave the iPhone app
- Switch your version of the app to iCloud's permanent area, and leave the test version in the development area
- Upload everything you've played since milestone 3
- Ask iCloud's database when the app opens, and every 30 seconds while it's open if nothing was announced (D-056)
- If a database is damaged, offer to fetch everything from iCloud

**Dependencies:** milestones 2, 3 and 5.

**Risks**

- Milestone 2 tried only a few general records. Hundreds of real games could behave differently.
- iCloud may announce changes late, and the Mac is mostly not told (R-011, D-056).

**Testing**

- The 18,000 random histories from Phase 5 again, now with the real code
- 100 changes on your real devices, 20 of them made on both while offline
- Full storage, a different account and deleted data, played through with a pretend iCloud
- An older and a newer version of the app side by side
- Limits for handing over and saving changes, and the real time until the other device shows them
- **Your check:** start a game on the iPhone and go on with the Mac. Then play on both in flight mode, and connect again.

**Complete when**

- No history loses anything or ends with a difference.
- After the real changes, both devices hold exactly the same records.
- The time iCloud takes is measured and written down. It has a target, but no limit.

### Milestone 7: Reviews, what happened

**Objective:** a review of any game that you can trust and that gives the same answer every time.

**Features**

- The summary: accuracy for both players, the graph, move counts by label, the opening
- All moves, each with its label and pin, including Strong and Brilliant
- The graph in the Games list
- Reviews that can be stopped and continued
- Your Chess.com rating in Settings, if you like. Reviews use it to judge what players at your level find.

**Technical tasks**

- Run four searches side by side, a first pass over the game, and a second, deeper one
- Work out labels, accuracy and key moments from the stored scores
- Find missed wins and saves in the same run, and store them as future puzzles
- Switch to the saving mode when the iPhone is hot, and pause when it's very hot
- Draw the graph with its audio version for VoiceOver

**Dependencies:** milestones 2, 3, 5 and 6.

**Risks**

- Your Mac missed the smoothness target during a review in Phase 6. This milestone measures it again with the real screen.
- A crash inside Stockfish closes the app (R-008). The review saves as it goes, so it can continue.
- Labels sometimes differ from Chess.com's, which doesn't publish its exact rules.

**Testing**

- A fixed set of 40 games, reviewed twice on each device
- Labels and accuracy for the 120 real games from Phase 5, worked out from the same stored scores and compared with the [separate test program](../experiments/README.md)
- Ten reviews in a row: time, memory and heat. One recording of the battery, because the engine now runs in the real app.
- Six searches instead of four, now that the real board exists
- **Your check:** review two games you remember well. Do the labels match your own feeling?

**Complete when**

- All four runs of the 40 games give the same labels.
- For the 120 games, every label and accuracy matches the test program. The only exceptions are rules changed since then, and each is listed.
- A review meets its limits for time, memory, smoothness and battery on both devices.
- A review that was stopped at a random point finishes with the same result.

### Milestone 8: Reviews, why

**Objective:** you learn something from every game, and the app never claims what it can't prove.

**Features**

- Key moments: try to find a better move first, then see the answer
- Reasons with numbered squares (D-015, D-034), missed chances and the better line with arrows
- How often players at your level find the move
- Your own variations from any position, and the engine's best lines
- The switch that shows the same lines on the analysis board (D-048)

**Technical tasks**

- Write the rules for all 15 patterns, each with the squares that prove it
- Turn stored facts into sentences, all in one list of texts
- Keep your variations beside the game and let them sync

**Dependencies:** milestone 7.

**Risks**

- A wrong reason would cost more trust than a missing one. So when in doubt, the app shows only the better line.
- Many slips get no reason (R-005). That's a known limit, not a mistake to fix with guesses.

**Testing**

- A second program checks the proof behind every reason in at least 1,000 slips
- Reasons for the 120 games from Phase 5, from the same stored lines, compared with the test program
- Variations changed on both devices while offline
- Limits for Find a better move, for the engine's best lines (A-036) and for stepping
- **Your check:** go through the key moments of one of your Chess.com games. Is every reason true, and does it help?

**Complete when**

- The second program finds no false reason, in at least 1,000 slips and 100 brilliant or strong moves (A-041).
- Key moments and right answers match in games with a known review. The share of players who find a move is the one Maia-3 gave. Variations survive a restart and sync.
- In the 120 games, the app explains the same slips as the test program: 74% of blunders, 46% of mistakes and 40% of inaccuracies. Any difference is listed and explained.
- You found no false reason either.

### Milestone 9: Puzzles

**Objective:** training at your level that never runs out.

**Features**

- A starting rating you choose. It then moves with every rated puzzle.
- Sessions of ten, the daily puzzle, and missed puzzles that return after three days
- Puzzles from your own games
- After solving: the names of the patterns, and the line

**Technical tasks**

- Choose 150,000 puzzles from the Lichess collection with a published script, and fix the list of 2,000 daily ones
- Write the rating, the choice of the next puzzle and the return of missed ones
- Save attempts as practice days, which then sync

**Dependencies:** milestones 5 and 6. Milestone 8 for the puzzles from your own games. Your permission to download the Lichess collection, 311 MB.

**Risks**

- The puzzles could feel too easy or too hard. They're chosen a little below your rating, and that distance can be adjusted.
- The daily list can never change after 1.0, so it's checked with care.

**Testing**

- The worked example from the rating method's paper, and simulated players
- Every one of the 150,000 solutions played through by the app's own rules
- The same attempts arriving in any order on two devices
- Limit for the next puzzle
- **Your check:** one session of ten on the iPhone, today's puzzle on the Mac. Are both ratings the same afterwards?

**Complete when**

- The rating matches the worked example. Of 1,000 simulated players who start 300 points off, half are within 60 points of their true strength after 30 puzzles, and at most 1 in 5 is more than 100 off (D-059).
- No puzzle has an illegal or unfinished solution.
- On a set date, both devices show the same daily puzzle. A missed puzzle returns on the third day, not before, and leaves once solved.
- Games with a known review give the expected puzzles. Those and returned ones leave the rating alone.
- Both devices show the same rating after offline sessions on each.

### Milestone 10: Progress

**Objective:** a quiet look at how you're doing, and a fair opponent with one press.

**Features**

- Puzzle rating over time, results by theme, days you practised
- The quiet strength estimate (D-009), and the suggested opponent
- Opponents' labels that correct themselves, if you've entered your Chess.com rating (A-017)
- New reviews use the strength estimate where no other rating is known. Earlier reviews keep the level they were made with.

**Technical tasks**

- Work out everything from the stored attempts and games, and store no result
- Build the Progress screen

**Dependencies:** milestones 4, 6 and 9.

**Risks**

- You may not have ten counted games yet. Then the screen says how many are missing, and the tests use simulated ones.
- The estimate can look more exact than it is. It always appears as a range.

**Testing**

- Figures compared with a separate calculation
- 1,000 simulated players for the strength estimate
- Limit for statistics
- **Your check:** do the figures match what you remember? Is the suggested opponent fair?

**Complete when**

- Both devices show the same figures from the same records. Ratings, themes, days and corrected labels match the separate calculation.
- After ten games, the range shown is at most 120 points each way. It contains the true strength of at least 650 of the 1,000 simulated players. In Phase 5 it was 110 points and about 700.

### Milestone 11: Mac against iPhone

**Objective:** a full game between your two devices that survives every interruption.

**Features**

- Invite from either device, with time and colours
- Draw offers, resigning, and finishing later
- Going on after a lock, a call or a lost connection
- The six-digit code, if the keys haven't arrived
- "Update the app on your iPhone" when the versions don't fit

**Technical tasks**

- Build all messages and the comparison after every new connection
- Have the iPhone announce itself, again whenever it returns to the front, and the Mac call it (D-055)
- Upload the device's key again if the other doesn't appear within a minute (D-057)
- Let each device measure its own player's time
- Keep the iPhone's screen on and the Mac awake during a game
- Ask for access to the local network at the first use, and explain a refusal

**Dependencies:** milestones 2, 3, 5 and 6.

**Risks**

- The direct connection could be less stable over an evening than in the short test (R-006).
- iOS stops the app when the phone is locked. The game waits, by design.
- Sync and the link both carry the same game. The Mac's version is the official one.

**Testing**

- The 200,000 simulated games from Phase 5 again, now with the real code
- A connection that delays, drops and repeats messages. A wrong key. The code. An older and a newer version of the app.
- An hour in which the devices play each other by themselves, on battery power and without a Wi-Fi network
- Limits for finding, connecting again and answering
- **Your check,** about half an hour: play a whole game with someone, or against yourself. In the middle, lock the phone, take a call and carry it to another room.

**Complete when**

- No simulated game ends with different positions or clocks.
- Your real game continued after every interruption without a lost or doubled move.
- An unknown device is refused.

### Milestone 12: Real-board extras

**Objective:** the app is useful next to a real board.

**Features**

- The chess clock on the iPhone, which pauses when you leave the app (D-047)
- Scanning a board: photo, correction, then analysis or a game

**Technical tasks**

- Build the clock first, from the same code that games use
- Try the scanning model on photos of your own board before any screen is built
- Then add the download with its licence and a check that the file is the right one, the camera frame and the correction screen
- Let Settings delete the model again

**Dependencies:** milestones 3 and 5. For scanning, about 20 photos of your board and your permission for the 23 MB download.

**Risks**

- The model may read your board badly. It has only been tried by its author. Then you decide between the 63 MB version and a later release.
- The model's licence leaves a small doubt (D-029). It stays outside the app and its code.

**Testing**

- The clock over an hour with 200 presses, added seconds and a pause, compared with the calculated times
- 20 photos in different light, compared with the true positions
- Download interrupted, file altered, no internet, camera refused
- Limit for reading a photo
- **Your check:** play ten moves at a real board with the clock. Scan three positions and correct them.

**Complete when**

- After that hour, both sides' times are less than a tenth of a second off. Leaving the app stops both clocks, and so does reaching zero.
- In at least 16 of the 20 photos, you'd have to correct no more than three squares.
- If scanning moves to a later version, no trace of it is left on the screens.

### Release 1.0

**Objective:** a finished app on both devices, and code that anyone can read and build.

**Features:** only the About page is new.

**Technical tasks**

- Check the whole history for account names and keys. If anything turns up, the public copy starts with a clean history.
- Check every licence, and add the About page with the list and the dedication (D-046)
- Write the instructions, the known limits and the technical overview
- Build from a fresh copy without your accounts

**Dependencies:** all milestones, or all but scanning.

**Risks**

- Small faults add up at the end. The week of use is there to find them.
- Once the code is public, it can't be taken back.

**Testing**

- All tests and all limits once more, on both devices
- Battery while playing, reviewing and playing between the devices. Heat. A night in the background.
- A complete game, review and puzzle session with VoiceOver, and on the Mac with the keyboard alone
- The largest text size on every screen
- 20,000 games, and an update from every earlier milestone's database
- **Your check:** use the app as your normal chess app for a week (A-035)

**Complete when**

- The week passes without a crash or a lost move. Otherwise the week starts again after the repair. Smaller faults are repaired and checked, without a new week.
- A fresh copy builds and runs without your accounts and without iCloud.
- You say yes to publishing. Then the code goes public, and 1.0 is finished (D-004).

## Where each feature arrives

Every feature of the approved [scope](chess-feature-scope.md) has one place.

| Feature | Milestone |
|---|---|
| Rules and draws, either board orientation, haptics, the app's icon | 1 |
| Rating, natural pace, takebacks, restart, resigning, clocks and time controls, unfinished games, both iPhone orientations | 3 |
| Styles, practising an opening, Stockfish at full strength, hints, draw offers, sounds | 4 |
| Library, move history, PGN and FEN, Recently Deleted, analysis board (its engine switch: 8) | 5 |
| iCloud sync, working without iCloud | 6 |
| Summary, accuracy, graph, labels with Strong and Brilliant, your Chess.com rating | 7 |
| Key moments, reasons, missed chances, better line, how often your level finds it, variations | 8 |
| Adaptive puzzles, sessions, daily, missed ones, those from your own games | 9 |
| Rating history, themes, days practised, strength estimate, suggested opponent, labels that correct themselves | 10 |
| Finding, pairing, playing without internet or Wi-Fi network, going on after a break | 11 |
| Chess clock, board scanning | 12 |
| Mac menus, shortcuts, gestures and context menus. Light and Dark, and all accessibility requirements. | With each screen, from 1 on |

## What gets measured when

A limit counts from the milestone in this table onwards, and again at every later one.

| Limits | From milestone |
|---|---|
| Starting, dragging, late frames, longest pause, buttons, memory of the first screen, processor use with the board still and moving | 1 |
| Memory after Stockfish closes. First figures for iCloud and the link. | 2 |
| Opponent ready and replying, saving, processor use of a running clock, memory while playing, leaving and coming back | 3 |
| Hint, draw offer, tricky style, Stockfish as opponent, stopping a search. Memory, and coming back to the app, with both engines. | 4 |
| Games list, search, stepping, import, export | 5 |
| Handing over and sending changes, also when you leave the iPhone app. 200 games arriving, time to the other device. | 6 |
| Reviews: time, memory, processor use, smoothness, heat, battery. Opening a game with its review. | 7 |
| Find a better move, and the engine's best lines | 8 |
| Next puzzle | 9 |
| Statistics | 10 |
| Finding, connecting again, a move there and back, battery during a game between the devices | 11 |
| Reading a photo | 12 |
| Battery while playing, a night in the background | Release |

## What Claude needs from you

| When | What |
|---|---|
| Before milestone 1 | Your approval of the final specification. The folder for the project, and where its private copy may be kept. Your yes to the app's identifier, and to a list of downloads with source and size. The iPhone, connected or on the same Wi-Fi. |
| Milestone 2 | Your yes to the iCloud container, whose name you see first, and to making its layout permanent. A few minutes without a Wi-Fi network. |
| Milestone 5 | Your games from Chess.com, as a PGN file |
| Milestone 7 | The phone without a cable for about ten minutes. Your Chess.com rating, if you like. |
| Milestone 9 | Permission for the 311 MB download |
| Milestone 11 | An hour with both devices on battery and without a Wi-Fi network. You disconnect them and connect them again, but needn't stay. |
| Milestone 12 | Photos of your board, and permission for the 23 MB download |
| Release | The phone without a cable for the battery tests and overnight, a week of use, and permission to publish |
| Every milestone | Your check and your yes |

## Why the internal names stay neutral

Apple's help warns that an [iCloud container's name](https://help.apple.com/xcode/mac/current/en.lproj/devcae40ccb9.html) can't be deleted, so it should be chosen carefully. The app is called Mateo (D-046), but that might change later. So the container and the app's identifier get a neutral name that you never see on screen (A-033). The app itself can then be renamed at any time without losing its iCloud data.

## After 1.0

This follows the approved scope. None of it is planned in detail, and you choose the order.

1. Board scanning, if it was moved
2. Patterns across your games, once there are enough reviewed ones
3. The daily puzzle widget, Spotlight and Handoff
4. Two players on one device, and import from Chess.com by username

Further away: friends' devices and online play, the App Store (R-001), an iPad layout, more languages, opening statistics and endgame tablebases.

Once a year, the app has to be installed again from Xcode, because an installed build stops opening after 365 days.

## What could still change this plan

- **Milestone 2 brings bad news.** Then you decide before milestone 3 starts.
- **The guess for the time is wrong.** Milestones 1 and 2 will show it.
- **An update of iOS, macOS or Xcode changes something** during the work. Then the tests of every finished milestone run again first.
- **You change your mind.** After every milestone is a good moment. The change goes into the decision log with what it costs.
- **The work spans many sessions,** and Claude doesn't remember one in the next (R-013). So everything needed to continue is kept in the project: documents, tests and results. That includes the [test programs from the planning phases](../experiments/README.md).
