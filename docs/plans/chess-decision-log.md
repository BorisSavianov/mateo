# Chess app: decision log

Last updated: 2026-12-27. Phase 1 (Product Vision) is finished. Phase 2 (Feature Discovery) is finished, and you approved the [feature scope](chess-feature-scope.md). Phase 3 (Design and User Experience) is finished: you approved the look, and the details are in the [design document](chess-design.md). Phase 4 (Technical Architecture) is finished, and you accepted the [architecture](chess-architecture.md) by starting Phase 5. Phase 5 (Data and Systems Design) is finished, and you accepted the [data design](chess-data-design.md) by starting Phase 6. Its exact rules are in the [data reference](chess-data-reference.md). Phase 6 (Performance Strategy) is finished, and you accepted the [performance strategy](chess-performance.md) by starting Phase 7. Phase 7 (Product Roadmap) is finished, and you accepted the [roadmap](chess-roadmap.md) by starting Phase 8. Phase 8 (Final Product Specification) is finished, and you approved the [specification](chess-specification.md) (D-049). Milestone 1 (the board) is finished (D-052). Sources are in the [research notes](chess-research-notes.md).

Confirmed decisions are yours. Assumptions are Claude's until you confirm them. Implementation is authorized by D-049: the specification, one milestone at a time.

## Vision (draft wording, yours to edit)

A beautiful chess app for your Mac and iPhone that plays like a person, explains your games in plain words, and locks nothing away.

## Confirmed decisions

### D-001: A personal project, published as open source

- **Date:** 2026-12-25, amended the same day
- **Decision:** The source code is public. The project is still personal: success means you enjoy using it, not sales or market share.
- **Alternatives considered:** personal first but release-ready (Claude's recommendation), strictly personal, commercial closed source.
- **Rationale, in your words:** "Do not think of this as a product that must sell. Even open-source, this is still a personal project."
- **What it commits us to:**
  - The app's licence must be compatible with Stockfish's GPL v3.
  - Every bundled piece set, sound, font and dataset must be licensed for redistribution.
- **App Store:** the option you first chose included an App Store release. D-004 leaves that for after 1.0.

### D-002: A mix of four strengths

- **Date:** 2026-12-25
- **Decision:** The app combines all four proposed directions rather than leading with one.
- **How they fit together (Claude's reading):**
  - *Chess on human terms* is the idea behind the opponents, reviews and puzzles.
  - *Explaining your moves* is what the reviews are for.
  - *The finest board on Apple devices* is the standard for everything.
  - *Everything free, no limits* means no purchases and nothing locked.
- **Alternatives considered:** leading with any one of the four. Claude recommended chess on human terms.
- **Tie-breaker:** when two pull against each other, the priority order in section 2 of your brief decides: user experience and visual design come before chess functionality.

### D-003: Design 1.0 around improving players

- **Date:** 2026-12-25
- **Decision:** Wording, depth and defaults fit players rated about 800 to 1800 on Chess.com's scale.
- **Alternatives considered:** beginners below 800, advanced players from 1800, everyone equally.
- **Rationale:** These players know the rules and lose games for reasons the app can name, such as missed tactics, loose pieces and unsafe kings. You accepted Claude's recommendation.

### D-004: Version 1.0 is finished when it runs on your own devices and the code is public

- **Date:** 2026-12-25
- **Decision:** 1.0 runs on your Mac and iPhone, and anyone can read and build the code. There is no App Store or TestFlight release in 1.0.
- **Alternatives considered:** App Store release, TestFlight for friends.
- **Rationale:** It fits a personal project, saves the onboarding, support and App Review work, and puts off the GPL question (R-001). You accepted Claude's recommendation.
- **What it commits us to:** someone building the code without your iCloud account must still get a working app, so sync has to be optional. Licences stay clean so that a later App Store release remains possible.

### D-005: Play on the iPhone, study on the Mac

- **Date:** 2026-12-25
- **Decision:** You expect to play quick games and solve puzzles on the iPhone, and to review games on the Mac. Both get equal design attention.
- **Alternatives considered:** Mac-led, iPhone-led, device-against-device play first.
- **What it commits us to:**
  - A game finished on the iPhone must be ready to review on the Mac without any manual step, so sync is core to 1.0.
  - Every feature in the brief still exists on both devices. Only the emphasis differs.

### D-006: Calm, with a tactile board

- **Date:** 2026-12-25
- **Decision:** The board has weight, texture and sound. Everything around it stays quiet, with no streak pressure or confetti.
- **Alternatives considered:** warm and classic, sharp and competitive, playful and encouraging.
- **Rationale:** It suits short phone games and long study sessions, and it matches your dislike of clutter. You accepted Claude's recommendation.
- **What it leaves open:** visual design, since settled by D-020. The brief also asks to consider streaks and daily challenges, which can work against this (Q-011).

### D-007: What the app does differently

- **Date:** 2026-12-25
- **Decision:** Opponents feel human, nothing clutters or interrupts the board, and nothing is limited or locked.
- **Rationale:** These are the three annoyances you picked in the chess apps you've used.
- **Claude's reading:** you didn't pick "reviews that don't explain", so the opponent is the feature to get right first. Reviews remain mandatory, as the brief says.

### D-008: Mac-to-iPhone play supports your own two devices

- **Date:** 2026-12-25
- **Decision:** In 1.0, whoever plays you borrows your Mac or your iPhone. Friends' own devices are not supported yet.
- **Alternatives considered:** friends' devices too.
- **Rationale:** Both devices use your iCloud account, so pairing may not need a code. Friends would also need the app, which D-004 doesn't provide for. You accepted Claude's recommendation.

### D-009: A quiet strength estimate instead of a visible rating

- **Date:** 2026-12-25
- **Decision:** The app privately estimates your strength from finished games against the computer and uses it to suggest a fair opponent. It appears in statistics and never pops up after a game.
- **Alternatives considered:** a visible rating after every game, no rating.
- **Rationale:** It fits D-006 (calm) and still supports fair matches. You accepted Claude's recommendation.

### D-010: Real-board extras are a chess clock and board scanning

- **Date:** 2026-12-25
- **Decision:** 1.0 includes a two-sided chess clock on the iPhone, and scanning a real board with the camera to get its position.
- **Not chosen:** a dedicated screen for entering whole games. The analysis board lets you play the moves in by hand, which is enough to review a real-board game.
- **Rationale:** Your choice. Claude had advised leaving scanning for later, because it was hard to make reliable. That advice was out of date: see the evidence below.
- **Evidence:** [ChessQ V6 Nano](https://huggingface.co/joelseytre/chessq-lite) has 12 million parameters and a 23 MB Core ML version. Its original model read 5,772 of 6,605 held-out board images perfectly (87%).
- **What it commits us to:**
  - A correction step for misread squares. You also set whose move it is and the castling rights, which a photo can't show.
  - The model's PolyForm Noncommercial licence doesn't fit the GPL, so the app downloads the model separately, and only if you use scanning (Q-014).

### D-011: Quiet puzzle history, no streaks

- **Date:** 2026-12-25
- **Decision:** A daily puzzle is available. Practice days appear in statistics. There is no streak counter and no reminder.
- **Alternatives considered:** optional streaks, visible streaks.
- **Rationale:** The brief asks to consider streaks and daily challenges, and this keeps the useful part without working against D-006. You accepted Claude's recommendation.

### D-012: Your own mistakes become puzzles

- **Date:** 2026-12-25
- **Decision:** When a review finds a clear win or save you missed, it becomes an unrated puzzle for later.
- **Alternatives considered:** using only the public puzzle collection in 1.0.
- **Rationale:** It connects playing, reviewing and practising. These puzzles are unrated because a position from your own game has no measured difficulty, so rating it could inflate or deflate your score. You accepted Claude's recommendation.

### D-013: English only in 1.0

- **Date:** 2026-12-25
- **Decision:** Menus and explanations are in English. The code stays ready for more languages.
- **Alternatives considered:** English and a second language.
- **Rationale:** Explanations have to be written and checked separately for each language. You accepted Claude's recommendation.

### D-014: Opponents have a rating, an opening and a style

- **Date:** 2026-12-25
- **Decision:** Besides the rating, you can choose the opponent's opening and a style: natural, aggressive, solid or tricky.
- **Alternatives considered:** opening only (Claude's recommendation), rating only, named characters.
- **Rationale:** Your choice, knowing that a style makes the rating less accurate.
- **How we handle the cost:** measure each style against the natural version and adjust its label.

### D-015: Explain only what the app can prove

- **Date:** 2026-12-25
- **Decision:** A review gives a reason only when the app can verify it on the board. Otherwise it shows the better line without one.
- **Alternatives considered:** Apple's on-device language model rewording proven facts, a language model writing freely.
- **Rationale:** In a [2026 study](https://arxiv.org/abs/2608.04240), GPT-5.4 without tools got 22% of its claims about chess moves wrong, and Apple advises against using its on-device model for logical reasoning. You accepted Claude's recommendation.

### D-016: Reviews open on a summary, then branch

- **Date:** 2026-12-25
- **Decision:** A review opens on a summary. From there you go straight to the key moments or move by move.
- **Alternatives considered:** key moments first (Claude's recommendation), move by move first, summary first with a single path.
- **Rationale:** Your own variation on the options.

### D-017: Import is by PGN file only in 1.0

- **Date:** 2026-12-25
- **Decision:** Chess.com games come in as PGN files. There is no import by username.
- **Alternatives considered:** import by username on request (Claude's recommendation) or automatically.
- **Rationale:** Your choice. It matches the brief and keeps the app from contacting Chess.com.

### D-018: Board scanning is the first thing to slip

- **Date:** 2026-12-25
- **Decision:** If 1.0 takes too long, scanning moves to a later version before anything else does.
- **Alternatives considered:** opponent styles, your mistakes as puzzles, nothing.
- **Rationale:** Nothing else depends on scanning, and its model needs a separate download. You accepted Claude's recommendation.

### D-019: The 1.0 feature scope is approved

- **Date:** 2026-12-25
- **Decision:** You approved the [feature scope](chess-feature-scope.md) by starting Phase 3 with it. That includes the six changes from the brief it lists.
- **What it settles:** iPad stays outside 1.0 (A-002). The defaults A-003 to A-009 stand unless you object later.

### D-020: The look is the Pocket set, with modelled pieces

- **Date:** 2026-12-25
- **Decision:** The app looks like a travel chess set: mulberry leather, with modelled ivory and plum pieces on brass feet. The squares are plain, with no circles or wells.
- **Alternatives considered:** Satin, Score sheet and Lecture board, each drawn for both devices.
- **Rationale, in your words:** "Use the pieces of the pocket set, but not like coins, but just the pieces like modeled. I overall like the pocket set."
- **What it commits us to:** the [design document](chess-design.md). Claude modelled the pieces for this app, so they meet D-001's licence rule.

### D-021: Reviews pin the type of move on the board

- **Date:** 2026-12-25
- **Decision:** In a review, a pin on the move's square shows whether it was brilliant, a blunder or something between. Small numbered tabs link the reasons in the text to squares.
- **Alternatives considered:** labels in the text only, reasons without numbers.
- **Rationale:** You asked for a pin like Chess.com's. The shapes, brass rims and colours are our own, because the brief asks for an original look. You accepted Claude's recommendation to number the reasons.

### D-022: The advantage graph shows a score, and plus means White is ahead

- **Date:** 2026-12-25
- **Decision:** The graph is filled, in the style of the Satin direction, with the score in pawns. Plus means White is ahead, even when you play Black.
- **Alternatives considered:** plus meaning that you are ahead.
- **Rationale:** You asked for the style and the number. The sign follows the usual chess convention, so scores match other tools. You accepted Claude's recommendation.

### D-023: One board design, in light, dark and high-contrast versions

- **Date:** 2026-12-25
- **Decision:** 1.0 has no choice of board or piece themes.
- **Alternatives considered:** several board styles.
- **Rationale:** You accepted Claude's recommendation to finish one design properly.

### D-024: The iPhone game screen stays as drawn

- **Date:** 2026-12-25
- **Decision:** It has a full-width board, a lit side for whoever is to move, a time line for each clock, captured pieces, and a ruler for looking back.
- **Alternatives considered:** a calmer version without the ruler.
- **Rationale:** You said the first version "lacks something" and approved the second.

### D-025: The design details are accepted

- **Date:** 2026-12-25
- **Decision:** The finer details in the [design document](chess-design.md) stand (A-011), and the app's wording is US English (A-010).
- **Alternatives considered:** changing any of them first.
- **Rationale:** The design document said that starting Phase 4 accepts them. You started it and raised no objection.

### D-026: The app needs iOS 27 and macOS 27

- **Date:** 2026-12-25
- **Decision:** Older versions aren't supported.
- **Alternatives considered:** supporting older versions too.
- **Rationale:** Both your devices run 27.4, so there is one version to build and test for. You accepted Claude's recommendation.
- **What it commits us to:** anyone else who builds the app needs these versions too.

### D-027: Our code is under GPL v3 or later

- **Date:** 2026-12-25
- **Decision:** Everything written or drawn for the app carries the GPL, version 3 or later.
- **Alternatives considered:** AGPL v3 or later, the licence of Maia-3.
- **Rationale:** Stockfish and Lichess's app use the GPL, so code can move between the projects. The GPL and AGPL each allow combining with the other. You accepted Claude's recommendation.
- **What it commits us to:** Maia-3 keeps its AGPL licence and is listed separately. The script that converts it is published. Any code taken from Maia-3 stays under the AGPL.

### D-028: Our own rules for saving and sync

- **Date:** 2026-12-25
- **Decision:** Each device keeps its own database, using the GRDB library, and our own layer on Apple's CKSyncEngine syncs them. If both devices added different moves to the same game, both versions are kept.
- **Alternatives considered:** Apple's automatic sync (SwiftData), and our own rules without a library.
- **Rationale:** With Apple's automatic sync the last device to save wins, so moves can disappear without warning. You accepted Claude's recommendation.
- **What it commits us to:** more code to write and test. GRDB is the only outside library besides Stockfish.

### D-029: The scanning model downloads on your first scan

- **Date:** 2026-12-25
- **Decision:** The app offers the 23 MB download the first time you scan a board, after showing the model's noncommercial licence.
- **Alternatives considered:** including a fully free model, which misread about 15% of squares on a wooden set it hadn't seen. Leaving scanning out of 1.0.
- **Rationale:** It keeps a noncommercial model out of a GPL app and its public code. Lichess's GPL app also downloads a model of the same family, from its own server. The GPL's authors haven't ruled on this, so a little doubt remains. You accepted Claude's recommendation.
- **Still true:** scanning is the first thing to slip (D-018).

### D-030: The pieces are ready-made images

- **Date:** 2026-12-25
- **Decision:** The app shows the approved pictures in several sizes. It doesn't draw the pieces live in 3D.
- **Alternatives considered:** live 3D.
- **Rationale:** The board is always seen from the same angle, so both would look the same. Images are simpler and do no 3D work while you play. You accepted Claude's recommendation.
- **What it commits us to:** 1.0 can't tilt the board or move the light.

### D-031: The architecture's other proposals are accepted

- **Date:** 2026-12-26
- **Decision:** A-012 to A-017 stand: the remaining technical choices, clocks that stop when you leave the app, no design of its own for the iPhone Duo, games that stay on the device after you sign out of iCloud, the range of opponents, and an optional field for your Chess.com rating.
- **Alternatives considered:** changing any of them first.
- **Rationale:** The architecture said that starting Phase 5 accepts them. You started it and raised no objection.
- **What it changes:** the scope said that opponent labels correct themselves from your results. They now also need your Chess.com rating, which you can enter in Settings (A-017).

### D-032: Repetition and fifty moves end a game on their own

- **Date:** 2026-12-26
- **Decision:** A game is drawn automatically when the same position appears for the third time, or after fifty moves each without a capture or a pawn move.
- **Alternatives considered:** a draw you have to claim, as in tournament rules.
- **Rationale:** Chess.com does the same, and the app has no arbiter to claim from. In 30,000 real Lichess games, where a third repetition doesn't always end the game, only three went on after one. You accepted Claude's recommendation.

### D-033: Deleted games wait thirty days

- **Date:** 2026-12-26
- **Decision:** A deleted game goes to Recently Deleted for thirty days on both devices. You can bring it back until then.
- **Alternatives considered:** deleting at once, with a warning.
- **Rationale:** One wrong tap shouldn't cost a game, and it works the way Photos and Notes do. You accepted Claude's recommendation.
- **What it adds:** a Recently Deleted list in Games.

### D-034: Slips without a proven reason show only the better line

- **Date:** 2026-12-26
- **Decision:** D-015 stands. "Exposed king" and "weak pawn" are no longer reasons in 1.0.
- **Alternatives considered:** careful observations such as "Your king has less cover now", worded as something to notice.
- **Rationale:** On 120 real games at your level, the app could show a mate, or material lost or missed, for 74% of blunders and 46% of mistakes. The exposed king rule fired on 17% of the other mistakes, but also on 7% of good moves, so it proves nothing. You accepted Claude's recommendation.
- **What it changes:** the scope and the architecture named both as reasons.

### D-035: Brilliant appears about once in forty games

- **Date:** 2026-12-26
- **Decision:** Brilliant needs a sound sacrifice that is clearly the best move, and that fewer than a third of players at your level would find.
- **Alternatives considered:** about once in 20 games, where another move may be just as good. About once in 110 games, where fewer than one player in ten would find it.
- **Rationale:** It should feel rare and still turn up now and then. The counts come from 1,529 real games at your level. You accepted Claude's recommendation.

### D-036: A setting lets the computer resign

- **Date:** 2026-12-26
- **Decision:** The computer plays on to the end by default. A switch in Settings lets it resign once it has had almost no chance for several moves.
- **Alternatives considered:** always playing on (Claude's recommendation), always resigning when hopeless.
- **Rationale:** Your choice. More than half of real games at your level end by resignation, but a side five pawns ahead still fails to win about one in seven.

### D-037: Weaker opponents may stalemate you as often as people do

- **Date:** 2026-12-26
- **Decision:** When it's far ahead, the computer may still stalemate you by accident, about as often as people of its rating do. Around your level that's about 1 in 20 won games that are played out. Stronger opponents do it less.
- **Alternatives considered:** never.
- **Rationale:** It keeps a small, real chance to save a lost game. You accepted Claude's recommendation.
- **What it changes:** A-012 said that the computer doesn't stalemate you when it's far ahead.

### D-038: The data design's proposals are accepted

- **Date:** 2026-12-26
- **Decision:** A-018 to A-024 stand: the limits for labels, how the computer treats draws and styles, several unfinished games, missed puzzles, imports, the three kinds of record that sync, and the rules between your devices.
- **Alternatives considered:** changing any of them first.
- **Rationale:** The data design said that starting Phase 6 accepts them. You started it and raised no objection.
- **What it changes:** a move is a blunder from 20 points of lost winning chance, not from 15 as in the architecture (A-018).

### D-039: The iPhone reviews at full speed

- **Date:** 2026-12-26
- **Decision:** A review runs as fast as the iPhone allows. Measured on yours, a 40-move game takes about 20 seconds and about 0.3% of the battery. If the phone gets hot, the app switches to a slower saving mode by itself.
- **Alternatives considered:** always the saving mode, with about 65 seconds and 0.2%. The saving mode only below 20% battery or in Low Power Mode.
- **Rationale:** Much of the saving is lost because the screen stays on longer. You accepted Claude's recommendation.
- **Correction:** the question gave 0.25% and 0.15%. A closer look at the same recording showed that both were too low. The comparison between the two stays about the same.

### D-040: The screen stays on for five minutes while you think

- **Date:** 2026-12-26
- **Decision:** In a game against the computer, the iPhone's screen stays on while it's your turn. After five minutes without a touch, the phone may lock as usual. The game is saved and its clock stops.
- **Alternatives considered:** always on during a game. The phone's own setting, which can go dark while you're thinking.
- **Rationale:** A lit screen used about 5% of the battery an hour in the test, so it shouldn't stay on for a forgotten phone. You accepted Claude's recommendation.
- **What it leaves alone:** in games between your own devices, the screen stays on throughout, as the architecture says.

### D-041: The performance strategy's proposals are accepted

- **Date:** 2026-12-26
- **Decision:** A-025 to A-029 stand: a target and a limit for every performance goal, four searches side by side, the same Maia-3 on both devices, what happens when you leave the iPhone app, and a fixed test at every milestone.
- **Alternatives considered:** changing any of them first.
- **Rationale:** The performance strategy said that starting Phase 7 accepts them. You started it and raised no objection.
- **What it changes:** when you leave the iPhone app, it asks for a little time to send its changes to iCloud, which the data design didn't have (A-028).

### D-042: Reviews first, then puzzles, then Mac against iPhone

- **Date:** 2026-12-26
- **Decision:** Once you can play the computer, with your games saved and in iCloud, the big parts follow in this order.
- **Alternatives considered:** puzzles first, Mac against iPhone first.
- **Rationale:** Reviews are the largest part and supply the puzzles from your own games, so problems there should show up early. You accepted Claude's recommendation.
- **What it leaves alone:** the connection between your devices still gets a short test early (A-031).

### D-043: You check the app after every milestone

- **Date:** 2026-12-26
- **Decision:** Each milestone ends with a short check by you on both devices. The next one starts only after your yes.
- **Alternatives considered:** four larger checks.
- **Rationale:** You steer the look and feel while changes are still cheap. You accepted Claude's recommendation.

### D-044: The code becomes public with 1.0

- **Date:** 2026-12-26
- **Decision:** The code stays private until 1.0. Before it's published, Claude checks it and its whole history for account names, and checks every licence.
- **Alternatives considered:** public from the first day.
- **Rationale:** Anything private that slips in would be public at once. You accepted Claude's recommendation.
- **What it leaves alone:** 1.0 still counts as finished only once the code is public (D-004).

### D-045: The roadmap's proposals are accepted

- **Date:** 2026-12-26
- **Decision:** A-030 to A-035 stand: twelve milestones and a release, the three uncertain parts in milestone 2, games kept from milestone 3 on, neutral internal names, five conditions for finishing a milestone, and a week of ordinary use before 1.0.
- **Alternatives considered:** changing any of them first.
- **Rationale:** The roadmap said that starting Phase 8 accepts them. You started it and raised no objection.

### D-046: The app is called Mateo

- **Date:** 2026-12-26
- **Decision:** The app is named after a friend's nickname. The About page has one joking line of dedication, about his tiramisu.
- **Alternatives considered:** Luft (Claude's first recommendation), Pocket Set, Lodestone, Brassfoot, Mateo Chess, "Your Move, Mateo", and the friend's real name.
- **Rationale:** You asked for something personal, because this friend inspired you to play again. "Mateo" also contains "mate", for checkmate and for friend. You accepted Claude's recommendation.
- **What was checked:** Claude found no chess app with this name on the App Store, GitHub or the web. Other apps called Mateo exist. That only matters for an App Store release, and it wasn't a trademark check.
- **What it commits us to:** project files use only the nickname, because the code becomes public.

### D-047: The chess clock pauses when you leave the app

- **Date:** 2026-12-26
- **Decision:** If you answer a call or leave the app, both times stay as they were.
- **Alternatives considered:** running on, like a real clock.
- **Rationale:** Games against the computer already work this way (A-013), and a call shouldn't cost anyone the game. You accepted Claude's recommendation.

### D-048: The analysis board can show the engine

- **Date:** 2026-12-26
- **Decision:** A switch shows Stockfish's score and three best lines. It's off at first.
- **Alternatives considered:** always on, or no engine.
- **Rationale:** You can think for yourself first. The part that does this is needed for reviews anyway. You accepted Claude's recommendation.
- **What it changes:** the scope and the design didn't say whether the analysis board has an engine.

### D-049: The specification is approved

- **Date:** 2026-12-26
- **Decision:** You approved the [specification](chess-specification.md), including A-036 to A-044. Implementation may begin, one milestone at a time, and each one stops until you've tried the app.
- **Alternatives considered:** changes first.
- **Rationale:** You answered "Yes, I approve it" when asked. Pressing the step button wasn't treated as approval.

### D-050: The app's identifier is app.mateo.chess

- **Date:** 2026-12-26
- **Decision:** The app is registered as app.mateo.chess, and the version used for tests as app.mateo.chess.test. Neither contains your name.
- **Alternatives considered:** an identifier with your user name in it (Claude's proposal) and app.quietboard.chess.
- **Rationale:** You asked for an identifier without your name.
- **What it changes:** A-033 proposed a neutral name. The identifier now contains "mateo". The app can still be renamed on screen, because the identifier is never shown. The iCloud container's name is asked again in milestone 2.

### D-051: The project's folder and private copy

- **Date:** 2026-12-26
- **Decision:** The project is in the folder Projects/mateo on your Mac, with a private repository on GitHub. Milestone 1 is built without helpers.
- **Alternatives considered:** a copy on this Mac only, and three reviewers for the finished milestone.
- **Rationale:** Your choices. You accepted the recommendation about the private copy.
- **What it commits us to:** nothing becomes public before 1.0 (D-044). Commits use your GitHub noreply address, so your email stays out of the history.

### D-052: Milestone 1 is finished

- **Date:** 2026-12-26
- **Decision:** Milestone 1 (the board) is finished. It is merged into `main` and marked with the tag `m1-board`. A-047 and A-049 to A-052, details of layout and marks that were waiting for your check, stand.
- **Alternatives considered:** changes first.
- **Rationale:** Your two checks on the iPhone passed, and you answered "Yes, finish it" when asked whether the Mac was right too.
- **What it changes:** nothing in the scope. Milestone 2 starts only when you ask. One check is listed as a known limit: in a full run on the iPhone SE simulator, Apple's contrast check faults "Copy position" in Dark ([results](chess-milestone-1.md#results)).

### D-053: The iCloud container is iCloud.app.mateo.chess

- **Date:** 2026-12-26
- **Decision:** The app and its test version share the container iCloud.app.mateo.chess.
- **Alternatives considered:** the neutral iCloud.app.quietboard.chess (A-033).
- **Rationale:** You answered "Yes, create it" to the name that matches the app's identifier (D-050).
- **What it changes:** the container exists and can never be deleted. It replaces the neutral name of A-033.

### D-054: The iCloud layout is permanent

- **Date:** 2026-12-26
- **Decision:** The permanent area holds one record type, `Item`, with a plain number `v` and encrypted `body`. It has no indexes and no permissions for the public database.
- **Alternatives considered:** deploying it as Apple's tools generated it, with two indexes on `v` and the default permissions for the public database.
- **Rationale:** You answered "Yes, make it permanent", and then "Remove, then deploy" for the extras the app has no use for.
- **What it changes:** fields can be added later but never changed or removed (R-010).

### D-055: The iPhone announces itself and the Mac calls

- **Date:** 2026-12-27
- **Decision:** For games between your devices, the iPhone announces itself and the Mac looks for it and connects. Either side can still invite, and the Mac still keeps the official game.
- **Alternatives considered:** the Mac announcing and the iPhone calling, as the architecture had it.
- **Rationale:** measured in milestone 2: without a network, the iPhone's call to the Mac never got an answer, and the Mac's call to the iPhone connected in under a second. You accepted Claude's recommendation.
- **What it changes:** who looks and who connects again, in the architecture and the message reference.

### D-056: The app asks iCloud every 30 seconds while it's open

- **Date:** 2026-12-27
- **Decision:** The app asks iCloud when you open it, and every 30 seconds while it's open if nothing was announced.
- **Alternatives considered:** asking only when the app opens, and otherwise waiting for announcements.
- **Rationale:** in milestone 2 the Mac was told of 2 changes in about 100. You accepted Claude's recommendation.
- **What it changes:** when changes arrive, in the specification, architecture, data design and roadmap.

### D-057: The app uploads its key again if the other device doesn't appear

- **Date:** 2026-12-27
- **Decision:** If the other device's key, or the device itself, hasn't appeared after a minute, the app uploads its own key again. The six-digit code stays as the other way.
- **Alternatives considered:** waiting, and going straight to the code.
- **Rationale:** in milestone 2 one upload from the iPhone had not reached the Mac after 20 minutes. Uploaded again, it arrived in 4 seconds. You accepted Claude's recommendation.
- **What it changes:** pairing, in the architecture, message reference and roadmap.

### D-058: Milestone 2 is finished

- **Date:** 2026-12-27
- **Decision:** Milestone 2 (the three uncertain parts) is finished. It is merged into `main` and marked with the tag `m2-uncertain-parts`.
- **Alternatives considered:** trying the untested case first.
- **Rationale:** all three questions have a measured answer, you accepted the three changes that follow (D-055 to D-057), and you answered "I accept it".
- **What it changes:** nothing in the scope. Milestone 3 starts only when you ask. One case is left untested and filed as issue #1: a connection made while both devices are already off every network.

### D-059: The puzzle rating may be further off after 30 puzzles

- **Date:** 2026-12-26
- **Decision:** After 30 puzzles, at most 1 in 5 simulated players may be more than 100 points from their true strength. The limit was 1 in 8. Half must still be within 60 points.
- **Alternatives considered:** puzzles within 100 points of your rating, which still left 13% further off in a trial, and 1 in 8 after 40 puzzles.
- **Rationale:** You chose to loosen the target, and Claude took 1 in 5 after 30 puzzles. Puzzles 50 to 250 points below your rating say too little for 1 in 8: in three runs of 1,000 players, 155 to 180 were further off.
- **What it changes:** the choice of puzzles stays as it was. The rating settles a little later than the first simulation promised.

### D-060: Milestones 4 to 12 are built before milestone 3 is accepted

- **Date:** 2026-12-27
- **Decision:** You asked Claude to finish everything and to work through the night without you. So the parts of all milestones were built side by side and joined on the branch `milestone-3`. No milestone counts as finished until your own check and the measurements on both devices are done.
- **Alternatives considered:** one milestone at a time with your check after each, as planned before.
- **Rationale:** your words. Claude made the open choices itself and wrote each one down, in the progress notes of the milestone it belongs to under "Choices made while building". They stand unless you object.
- **What it changes:** your checks come together at the end instead of one by one.

### D-061: The sounds, the puzzles and the scanning model are approved

- **Date:** 2026-12-27
- **Decision:** The sounds are good, so the app has them too, and not only the test version. Three downloads may be used: Lichess's puzzle collection (311 MB), the scanning model ChessQ (23 MB) and the text of the AGPL licence.
- **Alternatives considered:** leaving any of them out, as listed in [what needs you](chess-your-turn.md).
- **Rationale:** your words, after you had played and reviewed games on both devices.
- **What it changes:** milestone 9 has its puzzles. The model stays outside the app and its code as D-029 says: it was downloaded for the tests on this Mac, and the app asks before it downloads it on your iPhone.

### D-062: Scanning is built before it has seen your board

- **Date:** 2026-12-27
- **Decision:** The screens for scanning are built now. The roadmap wanted a trial on about 20 photos of your board first, and they aren't there yet.
- **Alternatives considered:** waiting for the photos.
- **Rationale:** You asked Claude to go on with everything, and with the app the photos are easy to take. Until they're counted, nobody knows how well the model reads your board.
- **What it changes:** nothing about the target. In 16 of 20 photos at most three squares may need correcting. Otherwise you decide whether scanning stays in 1.0 (D-018).

### D-063: iCloud and the game between your devices wait behind one setting

- **Date:** 2026-12-27
- **Decision:** Claude's choice, open to objection. The real app has everything for both. `MATEO_DEVICES = YES` in `Config/Local.xcconfig` adds them, and without it the app never offers them and lacks the permissions for them. It stays off until both have worked between your devices in the test version.
- **Alternatives considered:** switching them on now, or adding the parts to the real app only later.
- **Rationale:** your real games shouldn't be the first to meet the real iCloud. And what is only added at the end is tested least.
- **What it changes:** after your trial it takes one line and a new installation. iCloud is off in the app's Settings until you switch it on, and it uses iCloud's permanent area (D-054). The layout is already permanent there.

### D-064: You test in Mateo itself

- **Date:** 2026-12-27
- **Decision:** "I will test on the official mateo app. Remove all other apps." So Mateo on your devices is built with `MATEO_DEVICES = YES`, and Mateo Test and the leftover builds are gone.
- **Alternatives considered:** trying iCloud and the game between your devices in the test version first, as D-063 planned.
- **Rationale:** your words. iCloud stays off until you switch it on in Settings.
- **What it changes:** the setting stays `NO` in the committed files, so others build without both until they choose otherwise. Before milestone 6 counts as finished, your games are at stake in the trial, so export them first.

### D-065: The look is "Double bang"

- **Date:** 2026-12-27
- **Decision:** "Double bang". Chess's own marks are the app's voice, on paper and ink with one vermilion. The design is in [design.md](../design/redesign/design.md).
- **Alternatives considered:** Flag (an enamelled chess clock) and Lamplight (one lamp turned to the side to move), both in [directions.md](../design/redesign/directions.md).
- **Rationale:** you asked for drama and personality after using the built app, and for a design judged on the running app. You chose it after running all three.
- **What it replaces:** D-020 to D-025 and D-030 in how things look, sound and move. What they say about behaviour stands. Your request is in [brief.md](../design/redesign/brief.md).

### D-066: Choices made while building the look

- **Date:** 2026-12-27
- **Decision:** Claude's choices, open to objection. (1) The large type grows with your text size without a ceiling and shrinks only to keep a word whole. (2) Empty and failed screens show a chess mark instead of a picture of a board: `1.`, `?` or `?!`. (3) The new sounds are calculated with Python alone, so no package has to be downloaded. (4) The first look's drawings, piece renders and pin files are removed.
- **Alternatives considered:** keeping the large type from growing past a limit, and keeping the old files beside the new ones.
- **Rationale:** (1) Apple's accessibility check counts type that stops growing as only partly following your setting. (4) The repository's history keeps every old file.
- **What it changes:** how it looks at the largest text sizes, which you may want to see on your iPhone.

### D-067: Choices made after two reviews of the pictures

- **Date:** 2026-12-28
- **Decision:** Claude's choices, open to objection. (1) On the Mac, the title of the analysis board and of "Set up a position" heads the column beside the board, and the way to a game with your iPhone has a board beside it, as "New game" does. (2) A key moment you reach on the graph that isn't one says "Not one of the key moments." (3) At the largest text sizes a finished game shows "Review" and the other ways on above your band. During a game the screen scrolls as before (D-052). (4) Settings on the iPhone is ruled rows on the page. The Mac's Settings window stays the system's form.
- **Alternatives considered:** pinning the buttons at the bottom during a game too, which at the largest text would leave no room for your clock.
- **Rationale:** two fresh reviewers, shown only the pictures and the design, found these unfinished or out of reach.
- **What it changes:** how those screens look. No feature moves out of reach.

### D-068: Choices made after the third review of the pictures

- **Date:** 2026-12-28
- **Decision:** Claude's choices, open to objection. (1) At the largest text sizes a key moment's main button is held at the bottom, and the move is named before its graph. (2) On a short iPhone the board gives way in the key moments, so that the move and why it matters can be read; elsewhere in a review it keeps one width. (3) In a game, your clock is never smaller than your opponent's: where there is no height, your words and clock share a row. (4) A list that goes on below ends at its rule instead of showing through under it. (5) Figures are equal-width in clocks and in the largest numbers only.

### D-069: Choices made for the smallest iPhone at the largest text

- **Date:** 2026-12-28
- **Decision:** Claude's choices, open to objection. (1) When a game ends, "Review" alone is held at the bottom, and the other ways on stay under your band. This replaces part 3 of D-067. (2) On a very short screen, Play and Puzzles leave out the picture of the board. (3) After a solved puzzle the screen scrolls to how it went.
- **Alternatives considered:** a smaller board and smaller type, which the largest text setting asks the app not to do.
- **Rationale:** the screen tests, run on the smallest iPhone, found "Review" off the screen, "Start" under the tabs and the verdict behind the button.
- **What it changes:** how those screens look on a small iPhone with the largest text. Nothing moves out of reach.

### D-070: Mateo is public, and 1.0.0 goes to the App Store

- **Date:** 2026-12-30
- **Decision:** The repository becomes public with version 1.0.0, and the app is submitted to the App Store for iPhone and Mac. This replaces D-004, which left the App Store for later, and meets D-044.
- **Alternatives considered:** code only, with a notarised Mac download.
- **Rationale:** you asked for it.
- **What it commits us to:** a privacy policy, a support address and answers to App Review.

### D-071: The public contact is your Proton address

- **Date:** 2026-12-30
- **Decision:** It stands on the support and privacy pages and in `PRIVACY.md`.
- **Alternatives considered:** a new alias; GitHub issues only.
- **Rationale:** you chose it.
- **What it changes:** the address holds your surname, so this is the one exception to the rule about personal names.

### D-072: All documents are public

- **Date:** 2026-12-30
- **Decision:** The working documents stay in the repository, with their history.
- **Alternatives considered:** a tidy set; a fresh history.
- **Rationale:** you chose it.

### D-073: The website is one played game

- **Date:** 2026-12-30
- **Decision:** A static site on Vercel, built around the Opera Game, played as the page is read.
- **Alternatives considered:** a puzzle to solve; a printed poster.
- **Rationale:** you chose it. The game ends with a queen sacrifice and mate.

### D-074: Every feature ships in 1.0.0

- **Date:** 2026-12-30
- **Decision:** iCloud sync, the game between devices and board scanning are all in the store build.
- **Alternatives considered:** testing first; switching off what was not tried.
- **Rationale:** you chose it, and confirmed that the game between Mac and iPhone works.
- **What it leaves open:** iCloud sync and scanning on a real board have not been tried by you, and the week of use (A-035) has not happened.

### D-075: The licence risk on the App Store is accepted

- **Date:** 2026-12-30
- **Decision:** The app is submitted although R-001 stands. Mateo's own material gets an additional permission for Apple's stores.
- **Alternatives considered:** asking the Stockfish and Maia-3 authors first; staying out of the store.
- **Rationale:** you chose it. Lichess's app is published this way.

### D-076: The Mac app is also a direct download

- **Date:** 2026-12-30
- **Decision:** A notarised DMG, signed with a Developer ID certificate, on GitHub Releases and linked from the site.
- **Rationale:** you asked for it.

### D-077: Game Center, with one leaderboard

- **Date:** 2026-12-30
- **Decision:** The App Store versions use Game Center for one leaderboard of puzzle ratings. It is used only while the player is already signed in, and no sign-in window is shown. The disk image does not have it, because Apple does not allow it there. This replaces "leaderboards: not planned" in the specification.
- **Alternatives considered:** only ticking Game Center in App Store Connect, which the app would not back up; adding achievements, which each need artwork.
- **Rationale:** you asked for Mateo to be in Game Center.

### D-078: Mainland China is left out

- **Date:** 2026-12-30
- **Decision:** The app is offered in every country and region except mainland China.
- **Rationale:** Apple asks for documents there that the project does not have, and you said to skip China if it needs documents.

### D-079: The milestone tags removed

- **Date:** 2026-12-30
- **Decision:** The tags `m1-board` and `m2-uncertain-parts` are removed. Their commits stay in `main`: milestone 1 is `1bb196c` and milestone 2 is `a32300a`. Only release tags are kept.
- **Alternatives considered:** keeping them.
- **Rationale:** you asked for the stale tags to be cleaned up.

### D-080: The website redesigned, and built from the repository root

- **Date:** 2026-12-30
- **Decision:** The site keeps the one played game (D-073) and is laid out anew: the app's screens on the first page, five chapters on five marked moves, a ruler to step through the moves. `vercel.json` now stands at the root and names `site` as what is served. The reasons are in [website.md](../design/website.md).
- **Alternatives considered:** setting the root directory in Vercel's dashboard, which would not be recorded here.
- **Rationale:** you asked for the overhaul. Every address had answered 404, because pushes to `main` deployed the repository root.

### D-081: The website as a playable review

- **Date:** 2026-12-30
- **Decision:** The first screen is the position before 16.Qb8+, drawn at an angle, and the visitor plays the last two moves. Below it the site reviews the game at five marked moves, then shows the app's own screens. It plays the app's sounds once the visitor touches the board. The design is in [website.md](../design/website.md).
- **Alternatives considered:** a product page with large screenshots and short sections; a game in which the visitor finds Morphy's moves throughout.
- **Rationale:** you judged the page of D-080 plain, with screenshots that looked pasted in, and chose the review with one move to play.

### D-082: Version 1.1

- **Date:** 2026-12-31
- **Decision:** 1.1 brings SharePlay, an iPad layout, iPhone Duo layouts, VoiceOver and Bulgarian, built in that order, as written in the [1.1 plan](chess-version-1.1.md). SharePlay moves to 1.2 if a game with your friend hasn't worked by 17 January 2027. After that, Bulgarian is cut first, then the Duo layouts, then the iPad layout. This brings forward the iPad layout and more languages, which the specification left for later.
- **Alternatives considered:** VoiceOver first and SharePlay last; a separate protocol for SharePlay in place of the link between your devices.
- **Rationale:** you approved the plan. SharePlay depends on another person and on Apple's beta review, so it gets the most time.

### D-083: Version 1.0.1, a better teacher

- **Date:** 2026-12-31
- **Decision:** 1.0.1 (build 4) is built before 1.1, as written in the [1.0.1 design](../superpowers/specs/2026-12-31-coach-design.md). A tried move stays on the board and is named and explained, hints go from the idea to the piece to the square, Brilliant and Strong moves are animated, and Progress names the mistakes that repeat. A hint in a rated puzzle counts it as missed. It is installed on your Mac and iPhone and not submitted to the App Store.
- **Alternatives considered:** tried moves only in reviews; a hint that costs nothing; also practising every blunder, playing on from a position and showing threats.
- **Rationale:** you asked for the app to teach better, and chose these answers.

### D-084: Version 1.0.2, lessons

- **Date:** 2026-12-31
- **Decision:** 1.0.2 (build 5) adds Learn (twelve lessons on the middlegame and the endgame), "What's the plan?" in reviews and on the analysis board, and practice puzzles after the endgame lessons, as written in the [1.0.2 design](../superpowers/specs/2026-12-31-learn-design.md). It is built before 1.1.
- **Alternatives considered:** advice from fixed rules alone; a mined collection of drills; plans written by a language model.
- **Rationale:** you manage openings but are often unsure in the middlegame, and chose lessons joined to your own games. The reading says only what the board shows and what the engine's best lines do (D-015).

### D-085: The coach is 2.0, and craft is 3.0

- **Date:** 2027-01-01
- **Decision:** 2.0 is a coach that knows your games: it finds a mistake you repeat, teaches it, practises it and says whether it faded. Ideas that only polish wait for 3.0. The way there is the [roadmap to 2.0](chess-roadmap-v2.md): 1.2 brings your games in, 1.3 explains more mistakes, 1.4 works on one habit.
- **Alternatives considered:** one habit first without the work on reasons; more reasons alone; a course that adapts; both coach and craft in 2.0.
- **Rationale:** you split the two so that each can be finished properly, and combined the first two directions. A habit can only be named if its mistakes have a reason.
- **What it leaves alone:** the scope, dates and cut rules of 1.1 (D-082).

### D-086: 2.0 has conditions instead of a date

- **Date:** 2027-01-01
- **Decision:** the number is used only when the seven conditions in the [roadmap](chess-roadmap-v2.md#3-what-20-is) are true. One is that a habit of yours, chosen in advance, became rarer by a rule written down before. Releases before 2.0 have windows.
- **Alternatives considered:** autumn 2027, summer 2027, the end of 2027.
- **Rationale:** your choice. Repeated mistakes that become rarer are your measure of success. Public signs, such as reviews in the store, are welcome and not a condition.

### D-087: Games can be fetched by username

- **Date:** 2027-01-01
- **Decision:** from 1.2 on, Mateo fetches your public games from Chess.com or Lichess by username, only when you press a button. It needs no password or account. This replaces D-017.
- **Alternatives considered:** PGN files only; fetching by itself.
- **Rationale:** you accepted Claude's recommendation. A coach needs many games, and you play on Chess.com.
- **What it changes:** the app contacts those sites on request, and the privacy text has to say so.

### D-088: Free, offline, accountless and calm stay absolute

- **Date:** 2027-01-01
- **Decision:** no payments, tips, accounts, advertising, tracking, streaks, reminders, notifications or server, in 2.0 and after it.
- **Alternatives considered:** an optional reminder to practise; an optional tip.
- **Rationale:** you accepted Claude's recommendation.

### D-089: More proofs, and no language model

- **Date:** 2027-01-01
- **Decision:** D-015 stands. Mateo learns to prove the kinds of mistake that explain the most slips, and stops when the next one adds too little.
- **Alternatives considered:** Apple's model rewording proven facts; a model explaining freely.
- **Rationale:** your words: as many proofs as possible, yet still practical.

### D-090: iPad and iPhone Duo are checked in the simulator only

- **Date:** 2027-01-01
- **Decision:** both layouts ship in 1.1 without a try on a real device, and the README and the site say so.
- **Alternatives considered:** borrowing or buying an iPad.
- **Rationale:** your choice, knowing that support for iPad can't be withdrawn.

### D-091: iCloud sync and scanning have been used

- **Date:** 2027-01-01
- **Decision:** you report that iCloud sync works between your Mac and iPhone on 1.0.2, that scanning a real board works surprisingly well, and that Learn, puzzles and the chess clock work, after about a week of playing. This settles what D-074 left open.
- **What it leaves open:** the wrong squares in 20 photos were not counted (D-062), VoiceOver has not been tried by ear, and Learn had been out for one day.

### D-092: The road is tracked in a public GitHub Project

- **Date:** 2027-01-01
- **Decision:** the Project "Mateo: road to 2.0" holds every planned piece of work, with one milestone for each release. Private matters stay out of it.
- **Alternatives considered:** a private Project.
- **Rationale:** your choice.

### D-093: 3.0 is the best place to play and study

- **Date:** 2027-01-01
- **Decision:** after the coach come study tools (2.1), your games as a library (2.2) and a widget, Spotlight and Handoff (2.3). 3.0 then finishes everything to one standard. The number is used only when the eight conditions in the [roadmap](chess-roadmap-v2.md#4-what-30-is) are true, not before spring 2029. This replaces what D-085 says about 3.0, that it only polishes.
- **Alternatives considered:** only the perfect board; only features around the app; a study tool for stronger players; a target season; coming out with Apple's autumn release.
- **Rationale:** you accepted Claude's recommendation, and want study tools and features around the app most.
- **What it leaves alone:** everything listed under "Not doing" in the roadmap.

### D-094: Games played on from a position don't count towards habits

- **Date:** 2027-01-01
- **Decision:** from 1.2 on, games that don't begin from the usual position count neither towards habits nor towards a verdict. In 1.0.2 they do.
- **Alternatives considered:** leaving it as it is.
- **Rationale:** replaying your own mistakes would bend the result that 2.0 depends on.

### D-095: How a friend's game works

- **Date:** 2027-01-02
- **Decision:** the copy of the app that started SharePlay keeps the official game and knows itself by a random name in the activity. The call only carries the moves: each device keeps its own record, of a new kind that 1.0 holds back, and never sends the other your notes. Leaving a game, or the call ending, keeps it without a result; looking at another screen doesn't leave it. Play a friend is offered where the build may use iCloud, because Apple gives Group Activities only to a paid account.
- **Alternatives considered:** taking the role from which side SharePlay says started the session, which a restart forgets; keeping the game only on the host.
- **Rationale:** these were left to the building by the 1.1 plan (D-082).

## Facts

- Your rating is 800 to 1200 on Chess.com's scale (self-reported). Opponent calibration and explanations get checked in this range first.
- You play on Chess.com and on a real board.
- You use a MacBook Air (M4, 16 GB) and an iPhone 16. Both run version 27.4 of their system.
- An app you install from Xcode works for 365 days with your account. Installing it again renews it.
- Apple deprecated Multipeer Connectivity, which the brief suggests, in the iOS 27 and macOS 27 SDKs. Its replacement is Network framework.
- Xcode on your Mac is signed in to a paid individual developer team, so iCloud sync and installing on your iPhone are possible without a new membership.
- Stockfish's memory on your iPhone comes back with the remedy: the app holds 153 MB after closing the engines, against 314 MB without it (2026-12-26, [results](chess-milestone-2.md#results)).
- Over your Wi-Fi, the test version made 200 moves over the encrypted link without losing or doubling one, usually 20 to 31 ms there and back. An unknown key was refused (2026-12-26, [results](chess-milestone-2.md#results)).
- Without a network the devices connect directly when the Mac calls the iPhone, usually 19 to 34 ms there and back. When the iPhone called the Mac, it saw the Mac and never got its address, so no connection was made (2026-12-27, [results](chess-milestone-2.md#results)).
- iCloud Keychain passed the devices' keys, but one upload from the iPhone had not reached the Mac after 20 minutes. Uploaded again, it arrived in 4 seconds, and three new keys arrived in 3 to 29 seconds (2026-12-26).
- iCloud carried about 100 changes each way in both of Apple's areas and lost none. Saving took about 1.2 s. The iPhone was told of 94 changes in about 100 within 4 s. The Mac was told of 2 and got the rest by asking. Apple's engine does not fetch on demand without such an announcement, so the app asks iCloud's database itself (2026-12-26, [results](chess-milestone-2.md#results)).

## Assumptions

| ID | Assumption | To settle in |
|---|---|---|
| A-001 | Stockfish is the analysis engine. | Tested in Phase 4, now part of A-012 |
| A-002 | iPad is outside 1.0, because the brief names only Mac and iPhone. | Settled by D-019 |
| A-003 | Takebacks and hints are always allowed against the computer. A game that uses them is marked and doesn't count toward the strength estimate. | Stated to you, open to objection |
| A-004 | Time controls run from bullet to classical, plus custom times with increments and no clock. Rapid, 10 minutes, is preselected. | Stated to you, open to objection |
| A-005 | A wrong first move counts as a puzzle miss, but you can keep trying. | Stated to you, open to objection |
| A-006 | Missed puzzles come back after a few days until solved, without changing your rating. | Stated to you, open to objection |
| A-007 | A puzzle session is ten puzzles with a short summary, and you can carry on from there. | Stated to you, open to objection |
| A-008 | Opponents move at a natural pace, up to about five seconds on hard moves, with an instant option. | Stated to you, open to objection |
| A-009 | Reviews show accuracy for both players, but no rating estimate from a single game. | Stated to you, open to objection |
| A-010 | The app's wording is US English, as in "Philidor Defense". | Settled by D-025 |
| A-011 | The details in the design document that you weren't asked about stand. They cover navigation, motion, sound, haptics, Mac shortcuts, hints in two steps, and no close button during an iPhone game. | Settled by D-025 |
| A-012 | The architecture's other choices stand: our own rules module, Stockfish 19 with one thread for each position, Maia-3 with 23 million parameters on Core ML, an opponent that doesn't stalemate you when it's far ahead, Glicko-1, 150,000 puzzles, the Mac in charge of two-device games, and the split into modules. | Settled by D-031, except for stalemates (D-037) |
| A-013 | Against the computer, the clocks stop when you leave the app. | Settled by D-031 |
| A-014 | The iPhone Duo gets no design of its own in 1.0. When it's closed, the board shrinks so that everything fits. | Settled by D-031 |
| A-015 | Signing out of iCloud leaves your games on the device. | Settled by D-031 |
| A-016 | Opponents range from beginner level, below 800, to roughly 1900 on Chess.com's rapid scale, then Stockfish at full strength. The first labels are rough guesses, up to about 300 points off. | Settled by D-031 |
| A-017 | Settings has an optional field for your Chess.com rating. Without it, opponent labels and your strength estimate can't be tied to real ratings. This changes the scope, which said that labels correct themselves from your results. | Settled by D-031 |
| A-018 | Labels follow the rules in the data design. A move is a blunder from 20 points of lost winning chance, not 15, which matches Chess.com's published bands. **This changes the architecture you accepted.** | Settled by D-038 |
| A-019 | The computer accepts a draw in an ending when its chances are about even or worse, and earlier only when it's clearly worse. It never offers one. If you let it resign, it waits for four hopeless turns in a row. Styles have a mild effect, and tricky is labelled 50 points higher. | Settled by D-038 |
| A-020 | You can have several unfinished games. A takeback also puts the clocks back. A finished game never changes, and playing on from it starts a new game. Deleted games don't count toward your strength estimate. | Settled by D-038 |
| A-021 | Missed puzzles come back after three days, until solved once. The daily puzzle comes from a fixed list rated 1000 to 1500 and counts for your puzzle rating. You choose your starting rating once, and it can't be started again. | Settled by D-038 |
| A-022 | An import asks once which player is you and remembers the name. The same game isn't added twice. Importing a deleted game brings it back. | Settled by D-038 |
| A-023 | Three kinds of record sync: games with their reviews, days of practice, and settings. They're merged by the rules in the data design. With another iCloud account, the app asks whether to add your games to it, or turns iCloud off. | Settled by D-038 |
| A-024 | Between your devices, the whole game is compared after every new connection before the board opens. After a lost connection it opens again by itself. After "Finish later" it waits until one of you invites the other to go on. White's first move uses no time. | Settled by D-038 |
| A-025 | Every performance goal has a target and a limit for your two devices, as listed in the performance strategy. A limit changes only if you agree. | Settled by D-041 |
| A-026 | Reviews use four searches side by side and the same search size on both devices. On a very hot iPhone they pause. | Settled by D-041 |
| A-027 | The iPhone uses the same Maia-3 as the Mac, with 23 million parameters. The opponents' starting ratings stay as they are. | Settled by D-041 |
| A-028 | When you leave the iPhone app, it saves, asks iOS for a little time to send its changes, gives back the engines' memory and stops. **The sending is new compared with the data design.** Reviews don't go on in the background. | Settled by D-041 |
| A-029 | A fixed performance test runs on both devices at every milestone, and a milestone isn't finished while a limit is broken. Battery and heat are measured by hand before 1.0 and whenever an engine changes. | Settled by D-041 |
| A-030 | 1.0 is built in twelve milestones and a release, with the content and order in the roadmap. Each ends with an app that runs on both devices. | Settled by D-045 |
| A-031 | The direct link without a Wi-Fi network, iCloud, and Stockfish's memory on the iPhone are tried in milestone 2. That includes iCloud's permanent area, once its layout has worked in the development area. If one fails, you decide what changes before milestone 3 starts. | Settled by D-045 |
| A-032 | The games you play are kept from milestone 3 on. They stay on their device until milestone 6 sends them to iCloud. | Settled by D-045 |
| A-033 | The iCloud container and the app's identifier get a neutral name instead of the app's, because Apple never lets a container be deleted. | Settled by D-045 |
| A-034 | A milestone is finished only when its tests pass, no limit is broken, you've checked it, every screen is complete, and everything is written down. Only scanning may move to a later version without a new decision (D-018). | Settled by D-045 |
| A-035 | Before 1.0 is published, you use the app as your normal chess app for a week. | Settled by D-045 |
| A-036 | Where no lines are stored, such as on the analysis board, in variations and between key moments, the engine's three best lines come from a search of 1,000,000 positions. Target 1 second, limit 2. In 30 positions on the Mac it took 0.7 seconds, at most 0.84. The iPhone hasn't been measured. | Settled by D-049 |
| A-037 | A new game offers 3, 10 and 30 minutes. "Other" adds 1 minute, 2+1, 3+2, 5 minutes, 15+10, 90+30, custom times up to 3 hours with up to 60 seconds a move, and no clock. | Settled by D-049 |
| A-038 | Stockfish at full strength is the last stop on the strength ruler, without style or opening. The descriptions of the styles promise only what was measured. | Settled by D-049 |
| A-039 | The chess clock keeps the iPhone's screen on while it runs. After a pause, the player whose turn it is presses to go on. At zero both sides stop, and the one that ran out is marked. Its settings offer the times of a new game. Reset asks once while a game is running. | Settled by D-049 |
| A-040 | If two documents disagree, the newest entry in this log counts. After that, the specification decides what's in the app, and the detailed documents decide the exact rules and figures. | Settled by D-049 |
| A-041 | Brilliant and strong moves get a reason by the same proof as slips: a mate, or material that the move wins or saves compared with the next best move. In a test of 108 such moves, 67 got one. Until now the rules explained only slips, although the brief and the drawn Mac screen explain good moves too. | Settled by D-049 |
| A-042 | Play lists every unfinished game. You can delete one without a result. It waits in Recently Deleted like any other. | Settled by D-049 |
| A-043 | The Mac app can have several windows, and the same game opens only once. Against the computer, the clock runs while any part of the game can be seen. It stops when the window is closed, minimised or fully covered, or the app is hidden. | Settled by D-049 |
| A-044 | Choosing puzzles by theme and a list of all puzzles you've tried come after 1.0. The brief asked to consider both. Attempts are kept from the start, so a history can show them later. | Settled by D-049 |
| A-045 | XcodeGen builds the Xcode project from `project.yml`, and the generated project is committed, so that a stranger can open it without XcodeGen. | Built in milestone 1. Change it if you prefer |
| A-046 | Apple's accessibility check reports a contrast fault in Dark for the soft light on the page, also on a screen with nothing on it. The tests pass over that one complaint, and measure the contrast of every word and coordinate themselves. | Built in milestone 1 |
| A-047 | A coordinate on a square marked in brass is written in dark ink, and on a king in check in white. The design did not say, and light ink on brass could not be read well. | Settled by D-052 |
| A-048 | On the Mac, "Copy position" (Command-C) takes the place of the system's cut, copy and paste entries, because the app has no text to edit yet. | To settle when the app gets a text field |
| A-049 | Where taken pieces would squeeze a tray's words, they move up beside the name and overlap more. The drawing shows them beside the words, and cut-off words would be worse. | Settled by D-052 |
| A-050 | Where the trays stand beside the board (a phone on its side, an open iPhone Duo), the board takes the full height first, the trays are level with its top and bottom, and a button's words may take two lines. There is no drawing of this. | Settled by D-052 |
| A-051 | With Differentiate Without Color on, both squares of the last move get a dashed outline and the chosen square a solid one. The design doesn't draw this. | Settled by D-052 |
| A-052 | Where four buttons don't fit in a row (larger text, or a closed iPhone Duo held sideways), they stand two by two, and at larger text the screen scrolls rather than shrink the board. There is no drawing of this. | Settled by D-052 |

## Open questions

None. What can only be settled while building is listed in the [specification](chess-specification.md#still-open).

Closed: Q-001 and Q-003 (pricing) by D-002, Q-002 by D-003, Q-004 by D-027, Q-005 by D-004, Q-007 by D-005, Q-008 by D-006, Q-009 by D-007, Q-011 by D-011, Q-012 by D-010, Q-013 by D-017, Q-014 by D-029, Q-015 by the estimates behind A-016, Q-016 and Q-020 by the measurements behind A-027, Q-018 by D-030, Q-019 by D-026 and A-014, Q-017 (the name) by D-046, Q-021 (the chess clock) by D-047, and Q-006 (your rating) and Q-010 (where you play) under Facts.

## Risks

### R-001: App Store terms may conflict with the GPL

- **Accepted for 1.0.0** (D-075), which goes to the App Store (D-070).
- **Concern:** In its GNU Go case, which involved GPL v2, the Free Software Foundation said the App Store's usage rules are "further restrictions" the GPL prohibits ([FSF post](https://www.fsf.org/blogs/licensing/more-about-the-app-store-gpl-enforcement)). Stockfish's copyright belongs to its contributors, so we can't waive this on their behalf.
- **Precedent:** [Lichess's app](https://github.com/lichess-org/mobile) is GPL v3, bundles Stockfish and was last updated on the App Store on 2026-12-21. Its licence files contain no App Store exception that Claude could find.
- **Weighed in Phase 4:** we can add an App Store permission for our own code, but not for Stockfish or Maia-3. Decide on it before accepting code from anyone else, because every contributor would then have to agree. Asking the Stockfish team and offering the Mac app as a direct download wait until a release is planned.

### R-003: The engines on your iPhone

- **Mostly settled in Phase 6.** Both engines ran on your iPhone 16. A review takes 20 seconds and Maia-3 answers in about 6 milliseconds, as accurately as on the Mac. Seven minutes of reviews without a break made the phone hot and about 40% slower, but nothing failed.
- **Measured in milestone 2:** the remedy works for Stockfish on the iPhone: 153 MB stays after closing, instead of 314. Maia-3's memory and the real screens come on top.
- **Mitigation:** Check the limits at every milestone (A-029).

### R-004: Opponent ratings may be off by hundreds of points

- **Concern:** Public Lichess bots give Maia-3's strength against people, but their pages don't say how they choose moves. Converting their ratings to Chess.com is least certain up to about 1000, which is the lower half of your range. Labels could be off by up to about 300 points.
- **Ruled out in Phase 6:** the bots run a larger version than ours. In 4,500 games between the two, ours was level at 1000 and about 40 points weaker at 2200, so this hardly matters.
- **Mitigation:** Say "about", and tie the labels to your Chess.com rating if you enter it (A-017).
- **Correction:** this entry used to say that no measurement existed. The bots' ratings turned up in Phase 4.

### R-005: Many moves get no written reason

- **Concern:** D-015 favours trust over coverage. If too few mistakes can be explained, reviews would fall short of your brief.
- **Measured in Phase 5:** on 120 real games at your level, 74% of blunders, 46% of mistakes and 40% of inaccuracies get a reason. You kept D-015 knowing the first two figures (D-034). This is now a known limit of 1.0.

### R-006: The Mac-to-iPhone link is untested without Wi-Fi

- **Measured in milestone 2:** it works when the Mac calls the iPhone, and failed when the iPhone called the Mac. So the iPhone announces and the Mac calls (D-055). A connection made with both already off every network is still to be tried (issue #1).
- **Concern:** Apple documents direct connections between its devices without a shared Wi-Fi network, but this hasn't been tried with your two. A locked iPhone will probably drop the link.
- **So far:** over your Wi-Fi, your iPhone and Mac connected in 0.03 to 0.13 seconds, and a message usually took 6 milliseconds there and back. The connection was encrypted. The rules for broken connections held up in 200,000 simulated games.
- **Mitigation:** Prototype it early, and design every game to resume after a break.

### R-007: Modelled pieces may be harder to read than flat ones

- **Concern:** Pieces seen from an angle can look alike at 47 points, for example a bishop and a pawn. The design has only been seen as pictures, not on a phone in the hand.
- **Mitigation:** Build the board first once implementation is approved, test it at real size on your iPhone, and sharpen the outlines if any pieces get confused.
- **Tested in milestone 1:** you named all 24 pieces on your iPhone (26 December 2026).

### R-008: A failure inside Stockfish closes the whole app

- **Concern:** Stockfish shuts everything down if it can't get memory or a thread. A crash can't be contained either, because it runs inside the app. A missing network file no longer does this, because our own layer refuses it.
- **Mitigation:** Check the file before use, send it only possible positions, keep its memory small, and save every move first.

### R-009: Core ML may fall behind

- **Concern:** Apple now steers neural networks to its newer Core AI. Core ML still works and isn't deprecated.
- **Mitigation:** Maia-3 sits behind one small interface, so it can move to Core AI later.

### R-010: The iCloud layout can't be changed later

- **Deployed on 2026-12-26** (D-054).
- **Concern:** Apple's permanent iCloud area lets an app add fields but never change or remove them.
- **Mitigation:** The layout is a single general kind of record with one encrypted field, and the app decides what goes inside. So it should never have to change. It's still tried out in the development area before it becomes permanent, both in milestone 2 (A-031).

### R-011: Sync has only been simulated

- **Concern:** In 36,000 simulated histories the rules lost nothing, but they haven't run in the real iCloud. It's also unknown whether iCloud announces changes to builds you start from Xcode when they use the permanent area.
- **Measured in milestone 2, both areas:** nothing was lost. Builds from Xcode are told about changes, but the Mac mostly is not, so asking iCloud is needed and not only a precaution.
- **Mitigation:** The app asks iCloud's database when you open it, and every 30 seconds while it's open (D-056).

### R-012: The iCloud container can't be deleted

- **Created on 2026-12-26** (D-053).
- **Concern:** Apple's help says a container can never be deleted, so its name should be chosen carefully. A mistake would stay in your developer account.
- **Mitigation:** It gets a neutral name (A-033). Claude creates it only in milestone 2, after you've seen the name and said yes.

### R-013: The work spans many sessions

- **Concern:** Claude doesn't remember one session in the next, and your usage limit can interrupt the work at any point. Details could get lost or be decided twice.
- **Mitigation:** Everything needed to continue is kept in the project: documents, this log, tests and results. The test programs from the planning phases were only in a temporary folder and are now in [docs/experiments](../experiments/README.md). Each milestone ends in a working state.

R-002 (a close rival exists) was withdrawn, because D-001 means the app isn't competing.

## Other apps, as a source of ideas

From App Store listings and vendor pages on 2026-12-25. Claude has not used the apps.

| App | Platforms | What it lists | Limits it lists |
|---|---|---|---|
| [Chessful](https://apps.apple.com/us/app/id6761336870) | iPhone, iPad, Mac | On-device Stockfish review with plain-language explanations, training from your own mistakes, 40 opponents rated 400 to 2400, 15,000 offline puzzles, iCloud sync, no account | Free plan: 2 analyses and 3 puzzles a day, 10 opponents. The rest needs Pro. |
| [BEST CHESS](https://apps.apple.com/us/app/id6846323871) | iPhone, iPad | Unlimited free offline reviews and puzzles, move labels, evaluation graph, names missed tactics, more than 50 bots | Most lessons need a one-time purchase. |
| [Chess.com](https://support.chess.com/en/articles/8562418-what-does-each-level-of-premium-membership-get-you) | Not checked | Game review with coach explanations | Coach explanations on every move need a paid tier. |
| [Lichess](https://apps.apple.com/us/app/id1662361230) | iPhone, iPad; no Mac listed | Free and open source, bundles Stockfish | Not checked. |

Neither the Chessful nor the BEST CHESS listing mentions playing between your own Mac and iPhone, or opponents trained on human games.
