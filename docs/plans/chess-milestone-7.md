# Milestone 7: reviews, what they say

**Goal:** after a game, a review on the device: a graph, a label for every move, accuracy and the key moments, saved in the game's record.

**Spec:** [roadmap](chess-roadmap.md#milestone-7-reviews-what-they-say), [data reference](chess-data-reference.md), [design](chess-design.md), [performance](chess-performance.md). Built by Claude, without helpers.

**State:** incomplete. The modules are tested on the Mac and the app in the iOS simulator. Three screen tests still fail Apple's accessibility check, nothing is measured, and nothing was tried on the iPhone.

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

For whoever adds the ways in (the Games list and the end of a game):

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
- Screen tests in the simulator: the largest text size and stopping and continuing pass. The full walk, dark and the iPhone on its side fail Apple's accessibility check.
- The real app builds for the simulator.

## Apple's accessibility check

| Complaint | Cause | What fixed it |
|-----------|-------|---------------|
| Text size partly unsupported | The graph's words had a size limit | No limit. At very large sizes they sit above and below the graph |
| Clipped button after Stop | Buttons stood outside the scrolling area | At very large sizes they are inside it |
| Hit area too small | Each pin was an element of its own | Pins are decoration; the words or the button name the kind |
| Contrast of a disabled button | "Previous moment" at the first moment | Only what can be done is offered |
| Contrast of the score on the graph | `.position` gave it the whole graph as its frame | An alignment guide |

**Still open:** "potentially inaccessible text" and "contrast failed", with no element named, on the summary and the key moments. A clipped text complaint of the same kind came before them. Taking the graph's words out does not clear them. An untested guess: the marks drawn on the pins, which the check may read as text.

## Measurements

None. The test for 40 games twice, random stops, time and memory is written (`ReviewEngineTests`, run by hand) and has never run. So is the frame measurement (`-measure-review`).

## Not done

- The Mac app was never built or run: the 40 games, time, memory and smoothness on the Mac are open.
- Nothing was run on the iPhone: speed, memory, heat, battery, the saving mode on a hot device and the 40 games there.
- The older screen tests (play and board) were not run again, though the move list and Settings changed. The rating field and the Games list's small graph have no test and were not looked at.
- The ways into the screen belong to another part of the app.
- Six searches instead of four were not compared.
- VoiceOver was not tried by hand. Apple's automatic check and the audio graph's description are in place.
- Your own estimate of your level (from your games) doesn't exist yet, so that step of the level rules is skipped.
- "Find a better move" and the reasons belong to milestone 8.

## Wishes for the documents

- Decision log: a search takes the position without the game's history.
- Decision log: leaving the review's screen stops it, on the Mac too.
- Data reference, section 3: say that own puzzles are kept only for your side and are absent until looked for.
- Roadmap: day records of `entry` rows are written but not yet listed (milestone 9).
