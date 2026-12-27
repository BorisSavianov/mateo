# Milestone 12: real-board extras. Progress

**Goal:** the app is useful next to a real board.

**Spec:** [roadmap](chess-roadmap.md#milestone-12-real-board-extras), [data reference](chess-data-reference.md), D-047, D-029.

**Status: the chess clock and scanning are built and tested in the simulator.** How well scanning reads your board is unknown until there are about 20 photos of it. The milestone isn't finished.

## The chess clock

It's on the iPhone's Play tab and uses the same times and the same counting as games.

- **The first press starts the other side's clock,** as at a real board.
- **Closing or resetting pauses first.** So does leaving the app.
- **The state stays on this device** and comes back paused.
- **There's a close button** beside the three that are drawn.
- **Held sideways, both halves stay upright.**
- **New times count once you press "Use these times".**

These are choices the documents leave open. They stand unless you object.

## Scanning a board

It's in Games, under the plus, on the iPhone only.

1. **The question.** The first time, the app says that ChessQ is a download of 23 MB from its author and shows its licence (D-029). Nothing is downloaded before you agree.
2. **The download** comes from the author's page at a fixed version. The app checks its size and fingerprint, unpacks it and prepares it for the iPhone. After a failure nothing is left behind, and you can try again.
3. **The photo.** The square on the screen is exactly what the model gets.
4. **The correction.** You see the position with your photo below it. Squares the model wasn't sure of have a frame. You say whose move it is and who may castle.
5. **Then** the analysis board opens, and "Play from here" starts a game against the computer.

The photo stays in the iPhone's memory and is gone when you close the screen.

| Situation | What you see |
|---|---|
| You don't allow the camera | Why it's needed, and a button to Settings |
| The download stops | "The download stopped", with Try again |
| No board in the photo | "No board found. Try again with the whole board in the picture." |
| Anything else fails | "The photo didn't work", with Try again |

"Set up by hand" is there in each of these.

### What was tried

The real model read a picture of Mateo's own board, not a photo. On its flat drawing one to three squares were wrong, mostly bishops taken for pawns. All other pieces were right, also with the picture turned, darkened or tilted. A picture without a board gave no pieces. That says little about a wooden board in your light.

The app's own download was tried in the simulator with the real file: 1.3 s to fetch and prepare it, 0.6 s for the first photo and 0.1 s for the next ones. On your iPhone 16, `ScanMeasureTests` took 1.7 s to fetch and prepare it, 2.6 s for a first photo taken before the model was ready, and 0.04 s for the next ones. The limit is 5 s and the target 2. The same three squares were wrong as in the simulator.

### Choices made while building

- **It came before your photos** (D-062).
- **White moves and castling is allowed** where king and rook stand at home, until you say otherwise.
- **"Turn a quarter"** answers which side White sits on. The model mostly works it out by itself from the pieces.
- **"Play from here" is on every analysis board,** not only after a scan. Such a game doesn't count for your strength, as the [data reference](chess-data-reference.md) already says.
- **Settings can delete the model** while it's there.
- **The Mac offers no scanning.** Its version isn't allowed to reach the internet at all.

## Not done yet

- **About 20 photos of your board,** compared with the true positions. The target is at most three wrong squares in 16 of them.
- **The camera on a real iPhone**
- **The chess clock for an hour** with 200 presses on a real iPhone, with its sounds
- **Your check:** ten moves at a real board with the clock, and three positions scanned
