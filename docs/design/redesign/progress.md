# Redesign progress

Read [brief.md](brief.md) first, then this. The screens and states are listed in [audit.md](audit.md).

## Where it stands

- Branch `redesign`, made from `milestone-3`, in the worktree `.claude/worktrees/milestone-3`. Not merged, not pushed. On your "install" (2026-12-28) it replaced Mateo on your Mac and iPhone (Release build), without being opened.
- Stages 1 to 5 are done, apart from what is listed below. **Chosen: Double bang** (D-065), described in [design.md](design.md). Don't stop to ask about design again.
- Rules, engines, review results, storage, sync and the device link: no file of theirs changed. All changes to modules are in `BoardUI`.
- All tests passed on 28 December: the modules', and the app's 252 on an iPhone 16 simulator (243 passed, 9 measurements that are run by hand skipped). The app's unit tests also passed on the Mac (151). The smallest iPhone ran the play and puzzle screen tests.

## Checklist

- [x] Design system (colour, type, space, shape, light, motion, sound, haptics)
- [x] Pieces, board, marks, pins
- [x] Every screen in `audit.md`, on each device where it exists
- [x] App icon and launch colour
- [x] Stage 5: all sizes and settings photographed
- [x] Stage 5: five looks by a fresh reviewer; the last found two small things, both fixed
- [x] Stage 5: old remains removed
- [ ] Stage 5: all limits measured. Tests pass; the limits aren't measured (see below).
- [x] `design.md`, decision log, README, `chess-design.md` match the app

## Speed

The limits in `chess-performance.md` ask for a release build on a real device. Neither was possible: the Mac's screen was locked, so no frames were drawn, and the iPhone has no test version on it (D-064). Instead, the old and new look were compared on the iPhone 16 simulator, release builds, three runs of each in turn:

| While | Old | New | Limit |
|---|---|---|---|
| Dragging: late ms per second | 0.0 | 0.0 | 10 |
| Sliding: late ms per second | 0.0 | 1.7 to 4.9 | 10, target 5 |
| Sliding: longest pause | 17 ms | 35 to 55 ms | unresponsive at 100 ms |
| Processor, sliding and dragging | 4 and 9 % | 7 and 14 % | 25 % |
| Button to screen, median | 16 ms | 16 ms | 100 ms |
| Board still: processor | 0 % | 0 % | 1 % |

**Open regression:** on about one move in twenty a sliding piece drops a frame. The test slides about three pieces a second, far more than a game does. The main thread is about four times busier per move than before. Tried without success: keeping each piece as an image instead of a `Canvas` (less waiting for the GPU, the same late frames) and leaving out the bands (half the late frames). The cause isn't found. Next step: Instruments' SwiftUI template on a real iPhone.

To measure on the Mac, with the screen unlocked and nothing else running:

```bash
xcodebuild -scheme MateoTest -destination 'platform=macOS' -configuration Release -derivedDataPath build/mac build
build/mac/Build/Products/Release/MateoTest.app/Contents/MacOS/MateoTest -fresh YES -measure
```

## Not photographed

- Nowhere: a piece being dragged, your own clock's last ten seconds, the export dialog, the launch screen, the menu bar, a download in progress on the scan screen, a link between two versions, and progress that can't be read.
- On the iPhone only: confirmations, the More menu, custom time, the opening search with nothing found, an empty Recently Deleted, the games list with nothing found, its row menu, a finished puzzle set, puzzles that can't be read, a review where no move stands out, and a draw offered over the link. The Mac has the states that `capture.sh` lists.

## Faults in behaviour found on the way

- Review marks on a framed (Mac) board were placed for the old, wider frame. Repaired with the redesign.
- Once, a saved game opened right after an import lacked its opening's name above the board; a second try had it. Cause not looked into.
- "Play it out" at a move that isn't a key moment does nothing if the engine's line starts differently. The same code is on `milestone-3`; left as it is.
- On a Mac window of 1180 × 760 a saved game's board is kept small by the list and the move list beside it, as before the redesign. It grows with the window.
- Layout faults of the old screens are listed in `audit.md`.

## How to work here

- Photograph every screen: `Scripts/capture.sh ios <folder>` and `Scripts/capture.sh mac <folder>` (`-o "game play"` for some states, `-a dark` for one appearance). Contact sheet: `swiftc -O Scripts/sheet.swift -o build/sheet`, then `build/sheet out.png 900 6 <folder>/*.png`.
- Don't edit `capture.sh` while it runs. Run one review state at a time across devices: two engines at once are very slow.
- The test simulators made for this work are deleted. `capture.sh ios` needs one named with `-d`.
- `Vendor` in this worktree is a link to the main checkout's. Don't delete it.
- "Before" pictures of the main screens are in `before/`.
- Disk is short on this Mac. `build/` can be deleted; it is made again by building.
