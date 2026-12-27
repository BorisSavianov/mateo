# Milestone 7: reviews, what they say

**Goal:** after a game, a review on the device: a graph, a label for every move, accuracy and the key moments, saved in the game's record.

**Spec:** [roadmap](chess-roadmap.md#milestone-7-reviews-what-they-say), [data reference](chess-data-reference.md), [design](chess-design.md), [performance](chess-performance.md). Built by Claude, without helpers.

**State:** built and tested on the Mac and in the iOS simulator. Not tried on the iPhone, and no way into the screen exists yet in the app itself.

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

To be filled in.

## Measurements

To be filled in.

## Not done

- Nothing was run on the iPhone: speed, memory, heat, battery, the saving mode on a hot device and the 40 games there.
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
