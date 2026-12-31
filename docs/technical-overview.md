# Technical overview

How Mateo is put together, for anyone who wants to read or build it. The full reasoning is in the [architecture](plans/chess-architecture.md), the exact rules in the [data reference](plans/chess-data-reference.md) and every decision in the [decision log](plans/chess-decision-log.md).

## In one paragraph

Mateo is a SwiftUI app for macOS 27 and iOS 27. The app itself holds the screens and joins nine modules that don't know each other. Everything runs on the device: Maia-3 plays like a person of the strength you choose, and Stockfish judges. Games are kept in a SQLite file. There is no server and no account.

## The modules

Each module may use only `ChessCore`, and a test enforces that.

| Module | What it holds |
|---|---|
| `ChessCore` | The rules, positions, notation, PGN and openings |
| `GameSession` | A game as a list of events, with clocks and takebacks, and the game between two devices |
| `Engines` | Maia-3 through Core ML, Stockfish through a thin C++ layer, styles and hints |
| `Review` | Labels, accuracy, player levels, the reasons with their proofs, and the reading of a position's plans |
| `Lessons` | The twelve lessons: their positions, answers, goals and words |
| `Training` | Puzzle rating, the choice of the next puzzle, progress figures and the app's estimate of your rating |
| `Storage` | The database, backups, import and export, and the exchange through iCloud |
| `DeviceLink` | Finding the other device, pairing, and the encrypted connection |
| `BoardUI` | The board and its pieces |
| `Scanning` | Downloading and checking the model for photos of a board, and reading a position with it |

`App/Model` joins them, `App/Screens` shows them, and `App/Testing` is compiled only into the test version.

## How the main parts work

- **A game is its log.** Every move, takeback and ending is an event. A move is saved before the reply is asked for, so a crash costs nothing. Whatever is on the screen can be worked out from the log again.
- **The opponent draws its move by chance** from what Maia-3 expects a person of that rating to play. Styles shift those chances within limits, so a style doesn't change the strength.
- **Stockfish is unmodified.** Each search has one thread and a small table, and starts empty. The same position therefore always gets the same answer, and a review ends the same however often it's interrupted.
- **A reason is shown only with its proof.** For each mistake the app follows the engine's line to a quiet point and counts the material. If no pattern fits, it says only what the line shows. A second program, written separately, checks every claim on real games.
- **Syncing merges, it doesn't overwrite.** Two devices that changed the same game offline both keep their work. The rules are tested with thousands of made-up histories.
- **Between two devices the Mac decides.** Both keep the whole game and compare it after each connection. The iPhone then shows what the Mac says.

## Tests

- **Modules:** more than 700 tests, among them move counts for known positions, comparisons with python-chess and Stockfish, and simulated evenings of play between two devices.
- **App:** tests of the models, and screen tests in the simulator with Apple's accessibility check.
- **By hand:** `ReviewEngineTests`, `EngineMeasureTests` and the `-measure` argument take the figures that the [performance strategy](plans/chess-performance.md) sets limits for.

## Known limits

- **Only two devices are aimed at:** an iPhone 16 and a MacBook Air (M4). It may be slower elsewhere.
- **A review works one position at a time.** It doesn't see plans, and a quiet mistake often gets a label without a reason.
- **The rating estimates are estimates.** They come from Maia-3's figures and are converted to Chess.com's scale with public comparisons.
- **Board scanning hasn't been tried on photos of a real board,** and the exchange between devices is switched off in the app until it has been tried in the test version (`MATEO_DEVICES`). The progress notes `docs/plans/chess-milestone-*.md` say what is open.

## Licences

Mateo is published under the GPL, version 3 or later, because it contains Stockfish. The app's About page lists every part that comes from others. The model for scanning allows no commercial use, so it is neither in the app nor in its code: the app asks before it downloads it.
