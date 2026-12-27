# Milestone 7: reviews, what happened

**Goal:** after a game, a review on the device: a graph, a label for every move, accuracy and the key moments, saved in the game's record.

**Spec:** [roadmap](chess-roadmap.md#milestone-7-reviews-what-happened), [data reference](chess-data-reference.md), [design](chess-design.md), [performance](chess-performance.md). Built by Claude, without helpers.

**State:** incomplete. It's built, joined to the rest of the app and tested in the simulator. The Mac's figures are measured, with one open point. Three reviews were measured on the iPhone, and all met their limits.

## What was built

| Part | Where |
|------|-------|
| The run: four searches side by side, a first pass, a deeper one, Maia-3, stopping and going on | `Modules/Sources/Review/Run.swift` |
| Player levels | `Modules/Sources/Review/Level.swift` |
| Engine lines, stopping one search, Maia-3 from a list of positions | `Modules/Sources/Engines` |
| The review in a game's record, puzzles from your own games, figures for the Games list | `Modules/Sources/Storage/ReviewRecord.swift` |
| Engines and calculation joined, the review's state | `App/Model/Review*.swift` |
| Summary, key moments, all moves, progress, graph, pins | `App/Screens/Review*.swift`, `AdvantageGraph.swift`, `Pin.swift` |
| Your Chess.com rating in Settings | `App/Screens/RatingSetting.swift` |
| Stockfish's network in the real app too | `project.yml` |

## How the screen is opened

It opens from the end of a game and from a saved game (`AppModel.openReview`).

- `ReviewScreen(app:record:close:)` fills the whole window or screen. Without `close` it dismisses itself.
- `SmallGraph(graph:)` draws the small graph of a row, from `library.graph`. The same row has `accuracyWhite`, `accuracyBlack` and `opening`.
- A game that is on goes first: the screen pauses its review while `app.place == .game` and that game isn't over.
- The test app opens it with `-review "<moves>"`, with `-side b` and `-result 0-1:resignation` if wanted.

## How it behaves

- The review runs while its screen is open. Leaving the screen stops it and saves it, and opening it again goes on from there. On the iPhone it also stops when the app goes to the background.
- Each search gets the position alone, without the game's history, as in Phases 5 and 6. This makes the same game give the same figures every time. The engine therefore doesn't see a threefold repetition coming.
- Labels, accuracy and key moments are worked out from the stored figures each time and are never stored.
- A stored review is used again only if the moves, both engines and the search sizes are the same as this app's. Otherwise it starts again.
- A hot iPhone (thermal state "serious") keeps the searches on the efficient cores. At "critical" the review pauses until you continue it.
- Stockfish is opened for each run and closed after it, so that its memory comes back.

## Tests

- Module tests on the Mac: all pass except speed limits. Three failed while the Mac was heavily loaded. On a quiet Mac two of them passed, and `takesWellUnderATenthOfASecond` (milestone 8's reasons) still took 0.61 s under `taskpolicy -b`.
- App tests in the simulator: 70 pass. `ReviewEngineTests` is skipped unless asked for.
- Screen tests in the simulator: all seven pass, with the exceptions listed in [milestone 8](chess-milestone-8.md).
- The real app builds for the simulator.

## Apple's accessibility check

| Complaint | Cause | What fixed it |
|-----------|-------|---------------|
| Text size partly unsupported | The graph's words had a size limit | No limit. At very large sizes they sit above and below the graph |
| Clipped button after Stop | Buttons stood outside the scrolling area | At very large sizes they are inside it |
| Hit area too small | Each pin was an element of its own | Pins are decoration; the words or the button name the kind |
| Contrast of a disabled button | "Previous moment" at the first moment | Only what can be done is offered |
| Contrast of the score on the graph | `.position` gave it the whole graph as its frame | An alignment guide |

**Cleared later:** the last complaints, without an element named, came from the table of counts, the score on the graph and the dark pills behind the scores. Each row of the table is now read as one, the score is an element of its own, and the pills are pale.

## Measured on the Mac

A release build and the first ten of the 120 real games, of 40 to 106 half-moves. `ReviewEngineTests` repeats it.

| What | Middle | Slowest | Limit |
|---|---|---|---|
| First point on the graph | 0.44 s | **1.64 s** | 1 s |
| Graph and first labels | 3.9 s | 6.5 s | 10 s |
| Everything | 9.3 s | 15.6 s | 20 s |
| Opening a finished review again | 0.02 s | 0.03 s | none set |
| Longest time the app didn't respond | 7 ms | 53 ms | 100 ms |

- **The first point missed its limit twice in 17 reviews** (1.5 and 1.6 seconds), each time right after other programs had been busy. Five repeats on a quiet Mac all took 0.47. Loading Stockfish takes 0.15 seconds of that. The cause isn't proven.
- **Memory:** 566 MB at most, against a limit of 700. Ten reviews in a row left 6 MB more, against 20.
- **Stopped at random points 23 times in three games,** the reviews ended with the same figures as without a stop. Stopping took less than 5 milliseconds.
- **Forty real games reviewed twice gave the same figures and labels both times.** The middle one took 13.3 seconds. The slowest took 19.9, just inside the limit of 20.
- **Smooth while it runs:** 1.9 to 3.8 milliseconds late per second in three whole reviews, against a limit of 10. The longest pause was 34 milliseconds.

## Measured on the iPhone

On your iPhone 16, on 27 December 2026. Each review ran on its own screen.

| Game | Everything | Late frames | Most memory | Memory after |
|---|---|---|---|---|
| 62 half-moves | 22 s | None | 522 MB | 41 MB |
| 48 half-moves | 14 s | None | 565 MB | 42 MB |
| 55 half-moves | 15 s | None | 561 MB | 43 MB |
| **Limit** | 35 s | 10 ms per second | 700 MB | none set |

**Six searches instead of four** gave the same scores and labels in six games on the Mac, and took no less time: 17 seconds in the middle against 13 and 15. The six ran after the four, on a warm Mac. So it stays at four. In that run, a game of 53 moves took 20.3 seconds with four. The limit of 20 is for a game of 40.

**The iPhone and the Mac agree.** Of the 40 real games the iPhone finished 19, one after the other, and gave every move the same label and every position the same score as the Mac. The two games of 81 half-moves took 21 and 27 seconds, against a limit of 35. Two shorter ones took 38 and 60, late in the run. Whether heat or the locked screen caused it isn't known.

**Why such runs stop early:** iOS ended the test app because it kept calculating after the iPhone was locked. A locked app may use 48 seconds of processor time a minute. Mateo itself stops a review when you lock the iPhone or leave, and goes on when you're back, so this doesn't happen to it.

## Not done

- The cause of the two slow first points is open.
- Not run on the iPhone: the first point and the first labels, heat, battery, and the saving mode on a hot device.
- **The other 21 of the 40 games on the iPhone.** It has to stay unlocked for about 20 minutes.
- VoiceOver was not tried by hand. Apple's automatic check and the audio graph's description are in place.

## Wishes for the documents

- Decision log: a search takes the position without the game's history.
- Decision log: leaving the review's screen stops it, on the Mac too.
- Data reference, section 3: say that own puzzles are kept only for your side and are absent until looked for.
- Roadmap: day records of `entry` rows are written but not yet listed (milestone 9).
