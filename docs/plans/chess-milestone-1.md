# Milestone 1: the board. Implementation plan

**Goal:** move pieces by the rules on both devices, on the approved board.

**Spec:** [specification](chess-specification.md), [roadmap](chess-roadmap.md#milestone-1-the-board), [design](chess-design.md), [data reference](chess-data-reference.md). Built by Claude in one session, without helpers (D-051).

## Global constraints

- iOS 27.0 and macOS 27.0, Apple silicon. Swift 6 language mode.
- Apart from the app, a module may use only ChessCore and Apple's frameworks.
- No outside code library in this milestone. XcodeGen generates the project, and the generated project is committed.
- Identifiers: `app.mateo.chess`, and `app.mateo.chess.test` for the test version.
- Team and other account names only in `Config/Local.xcconfig`, which is never committed.
- App wording in US English, sentence case. Test first for every behaviour.

## Layout

| Path | Holds |
|---|---|
| `Modules/Package.swift` | ChessCore, GameSession, Engines, Review, Training, Storage, DeviceLink, BoardUI |
| `App/` | The app: screens, menus, status wording, and test-only screens under `App/Testing/` |
| `Tests/AppTests/`, `Tests/UITests/` | Tests that run inside the app |
| `Config/`, `project.yml`, `Mateo.xcodeproj` | Settings and project |
| `Scripts/` | `fetch-dependencies.sh`, `check.sh`, `make-assets.swift` |
| `Vendor/` | Downloaded files, never committed |

## Tasks

### 1. Scaffold and module rule
- Repository, `.gitignore`, GPL v3 text, settings files, package with eight modules.
- Test `ModuleBoundaryTests.modulesImportOnlyChessCore`: reads every source file and fails on an import of another of our modules. Watched failing once with a planted import.

### 2. Rules (ChessCore)
- **Produces:** `Square(index:)`, `Square("e4")`, `Piece(side:kind:)`, `Move(from:to:promotion:)`, `Move(uci:)`, `Position(fen:) throws`, `.fen`, `.legalMoves()`, `.isCheck`, `.applying(_:)`, `.san(for:)`, `.isDeadByMaterial`, `.canWin(_ side:)`.
- **Tests:** perft on six published positions; FEN read and written back; refusals of impossible positions; 2,000 positions with every legal move and its notation, made by python-chess; draw material by hand and against python-chess.

### 3. Games and endings (ChessCore)
- **Produces:** `Game(start:)`, `.position`, `.moves`, `.outcome`, `play(_:) throws`, `resign(_:)`, `agreeDraw()`, `flag(_:)`.
- **Tests:** mate, stalemate, third repetition (also with castling rights and en passant), fifty moves with and without mate, material, time against too little material, no move after the end.

### 4. Fetch script and second opinion
- `fetch-dependencies.sh` downloads Stockfish 19 and its network, checks SHA-256 and builds it into `Vendor/`.
- Test `StockfishComparisonTests`: legal moves equal Stockfish's on 100,000 random positions. It reports itself skipped when `Vendor/stockfish` is missing.

### 5. Board logic (BoardUI)
- **Produces:** `BoardGeometry(side:flipped:)` with `frame(of:)` and `square(at:)`; `PieceTokens` that keeps each piece's identity across moves; `@Observable BoardController` with `touchBegan`, `touchMoved`, `touchEnded`, `cancelTouch`, `activate(_:)`, `choose(_:)`, `turn()`, `restart(_:)`; `BoardWording` for what is spoken. Taking a move back comes with the milestone that needs it.
- **Tests:** flipping, edges, castling and en passant keep identities, illegal drops return, promotion waits for a choice, the other side's piece can't move.

### 6. Board view (BoardUI)
- Leather squares, coordinates, pieces from the approved images with their shadows, marks, promotion strip, lying king, turning, light, dark and high contrast, Reduce Motion, haptics, keyboard and the accessibility layer.
- **Tests:** in the app tests and screen tests of task 7.

### 7. App
- iPhone and Mac layouts, trays with captured pieces, "Start again", "Turn board", "Copy position", menus and shortcuts.
- **Tests:** status wording; screen tests for press, drag, promotion, checkmate, turning, the accessibility audit and the largest text size.

### 8. Test version
- Piece check: 24 positions, two seconds each. Drag check: 1,000 samples with the longest time. Fixed measurement: start, frames, pauses, memory, processor.

### 9. Icon, devices, documents
- Icon from the knight, shown as a picture. Install on both devices, measure against the limits, check the small screens in the simulator, write the README, and record results and limits.

## Review focus

Inputs the tests above could miss, and what should happen:

1. **A second finger or a second click during a drag:** ignored, the first drag finishes.
2. **A drop outside the board, or the app losing focus mid-drag:** the piece goes back.
3. **Turning the board or starting again during a drag or an open promotion strip:** both are cancelled cleanly.
4. **Pressing while a piece still slides:** the move counts at once.
5. **A window or screen change mid-game** (rotation, resize, folding the Duo): same position, same selection, no jump.

Each gets a test in task 5 or 7.

## Results

26 December 2026. Your two checks on the iPhone passed: the 24 pieces, and 1,000 drag samples with none over 100 ms, so the 220 ms one from Phase 6 didn't come back. **The milestone is not marked finished:** it waits for your yes on the Mac.

### Tests

On the final code:

- 63 package tests passed, including legal moves compared with Stockfish on the standard positions and on 100,000 random ones
- 25 app tests passed on the Mac, and 27 on the iPhone simulators (two of them only make sense there)
- 19 screen tests passed on an iPhone 17 simulator and on an iPhone Duo simulator, closed and open
- On an iPhone SE simulator 18 of the 19 pass in a full run. Apple's contrast check faults "Copy position" in Dark there. In a picture taken at the complaint the words measure 13.8 to 1, where 4.5 to 1 is required, and the test passed three times run alone, before the last changes to the buttons' layout.

Of the five inputs under review focus, the fourth, a press while a piece still slides, has no test of its own.

### Measured

Release build on your two devices, measured by the app itself.

| What | Target | Limit | iPhone 16 | MacBook Air M4 |
|---|---|---|---|---|
| Normal start until the first screen | 0.4 s | 0.6 s | 0.10 to 0.32 s | 0.23 to 0.36 s |
| First start after a new build | 1 s | 2 s | 0.19 to 0.30 s | 0.59 s |
| Board open, nothing happening | 0% | 1% of one core | 0.1% | 0.1 to 0.3% |
| Processor, pieces sliding | 15% | 25% | 18% | 17 to 19% |
| Processor, a piece being dragged | 15% | 25% | 10% | 11 to 13% |
| Delay from late frames, sliding | 5 ms/s | 10 ms/s | 0.3 to 1.2 | 1.3 to 1.4 |
| Delay from late frames, dragging | 5 ms/s | 10 ms/s | 0 | 0 |
| Longest pause, sliding | 50 ms | 100 ms | 27 to 36 ms | 42 to 43 ms |
| Longest pause, dragging | 50 ms | 100 ms | 17 to 20 ms | 17 ms |
| A button shows its reaction | 50 ms | 100 ms | 37 ms | 33 ms, longest 49 ms |

- Memory at the first screen was 45 to 63 MB on the iPhone and 65 to 73 MB on the Mac, and after the whole run 93 to 94 MB and 121 to 133 MB.
- Sliding pieces use more of the processor than the target, within the limit. It was 32% on the iPhone until the trays stopped animating their words.
- Earlier runs on the Mac, on earlier builds: delay 0 to 4.8 ms/s, longest pause 17 to 77 ms, processor 19 to 22%. Once the still board read 2.5%, above the limit. It didn't happen again and the cause isn't known.
- The dragging figures come from a script that moves a piece. Your drag check is the one with a finger.

Apple's Instruments recorded 18 seconds of sliding on the iPhone: 3 late frames, 2.8 ms of delay per second, and no hangs. That is within the target, and more than the app's own count of 1.2 for the same run, so later milestones don't rely on the app's count alone.

### Screens

Checked in the simulator: iPhone SE both ways round; iPhone Duo closed, half open and open; iPhone 17 in Light and Dark with high contrast, a turned board and checkmate. The smallest Mac window was checked with 15 taken pieces. Faults found and fixed:

- A long status was cut off beside 15 taken pieces.
- On the open Duo the board took only half the width.
- On the closed Duo held sideways the squares were 39 points, under the 44 required. The column beside the board is now narrower, the buttons stand two by two where four don't fit, and the board sits in the middle.
- At larger text sizes the buttons read "Turn b…" on the iPhone SE. They now stand two by two, and the screen scrolls when it doesn't all fit under the board.
- At the largest sizes the buttons' symbols lay over their words.
- Bold Text didn't reach the app's own typeface.
- Differentiate Without Color didn't change the board's marks.

### Not checked

- Your look at the Mac: playing with the pointer and the keyboard
- Haptics, VoiceOver and Voice Control on a real device
- A touch that the system takes away mid-drag, through the screen itself. The board's logic is tested.
