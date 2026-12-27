# Redesign progress

Read [brief.md](brief.md) first, then this. The screens and states are listed in [audit.md](audit.md).

## Where it stands

- Branch `redesign`, made from `milestone-3`, in the worktree `.claude/worktrees/milestone-3`. Not merged, not pushed.
- Stage 1 (audit): done.
- Stage 2 (three directions): done. **Chosen: Double bang** (D-065), described in [design.md](design.md). Don't stop to ask about design again.
- Stage 3 (design system, pieces, iPhone game): done.
- Stage 4 (every screen): every screen, the icon, sounds and haptics are redesigned in code. The last pictures, fixes and screen-test runs are under way.

## Next step

Run all screen tests (`MateoUITests`) on the new build, export the link tests' pictures, photograph every state on both devices, then stage 5: a fresh reviewer (one Sonnet subagent), measuring on the Mac, and the final report.

No box is ticked yet: a box needs Dark and Mac pictures and a clean run of the screen tests.

## Checklist

A box is ticked when the screen and all its states in `audit.md` are redesigned on each device where they exist, photographed in Light and Dark, tested and committed.

- [ ] Design system (colour, type, space, shape, light, motion, sound, haptics)
- [ ] Pieces, board, marks, pins
- [ ] Game, iPhone
- [ ] Game, Mac
- [ ] Play
- [ ] New game, style, opening choice, custom time
- [ ] Puzzles home, starting rating
- [ ] Puzzle, solved, missed, set finished
- [ ] Games list, search, filters, empty
- [ ] Saved game, delete, Recently Deleted
- [ ] Import, export, damaged or newer library
- [ ] Review: progress
- [ ] Review: summary and advantage graph
- [ ] Review: key moments
- [ ] Review: all moves, own lines, engine lines
- [ ] Analysis board, set-up, FEN, Add to Games
- [ ] Progress
- [ ] Chess clock
- [ ] Device link
- [ ] Scanning
- [ ] Settings, About, licences
- [ ] Navigation: tab bar, sidebar, menu bar
- [ ] App icon, launch colour
- [ ] Stage 5: all sizes and settings photographed
- [ ] Stage 5: fresh reviewer finds nothing that matters
- [ ] Stage 5: old remains removed
- [ ] Stage 5: all tests and limits
- [ ] `design.md`, decision log, README, `chess-design.md` match the app

## How to work here

- Photograph every screen: `Scripts/capture.sh ios <folder>` and `Scripts/capture.sh mac <folder>` (`-o "game play"` for some states, `-a dark` for one appearance). Contact sheet: `swiftc -O Scripts/sheet.swift -o build/sheet`, then `build/sheet out.png 900 6 <folder>/*.png`.
- Don't edit `capture.sh` while it runs. Run one review state at a time across devices: two engines at once are very slow.
- Test simulators made for this work, to delete at the end: "Mateo 16" and "Mateo SE".
- `Vendor` in this worktree is a link to the main checkout's. Don't delete it.
- "Before" pictures for the final report are in `before/`.
- Disk: about 8 GB free on 27 December 2026. `build/` holds about 1.2 GB. `build/proto` holds the prototypes and their pictures.

## Unresolved

- Not photographed because they need a camera, a download or a second device: see the blank cells in `audit.md`.
- "Before" pictures exist for the game and Play on the iPhone and for the game and a key moment on the Mac. None for other screens.
- Performance can't be measured on the iPhone here: MateoTest was removed from it on purpose (D-064).

## Faults in behaviour found on the way

- Review marks on a framed (Mac) board were placed for the old, wider frame. Repaired with the redesign.
- Once, a saved game opened right after an import lacked its opening's name above the board; a second try had it. Cause not looked into.
- Layout faults of the old screens are listed in `audit.md`.
