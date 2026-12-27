# Redesign audit

What the app looked like on 27 December 2026, at the start of the redesign.

## How the pictures were made

`MateoTest` (its own data) was built in Debug and photographed in an iPhone 16 simulator and as a Mac window of 1180 × 760, in Light and Dark:

```
Scripts/capture.sh ios <folder>
Scripts/capture.sh mac <folder>
swiftc -O Scripts/sheet.swift -o build/sheet && build/sheet sheet.png 900 6 <folder>/*.png
```

On the iPhone the review states aren't all photographed yet: in Light none, in Dark not "tried", "moves" or "line". Settings, About and the damaged library are missing there in Light too. The Mac has all of them. They are taken at the start of stage 3.

The names in the last column of the tables below are the names `capture.sh` uses.

## Screens, sheets and states

"Phone" and "Mac" say where each exists. A blank in the last column means there is no picture: the state needs a camera, a download, a second device or a fault that can't be staged yet.

### Play and new game

| Screen or state | Phone | Mac | Picture |
|---|---|---|---|
| Play, nothing unfinished | yes | yes | play-first |
| Play, a game to continue and others waiting | yes | yes | play |
| Delete an unfinished game, confirmation | yes | yes | |
| Play, a problem note | yes | yes | |
| New game against a person of a rating, with style choice | yes | yes | new |
| New game against Stockfish | yes | yes | new-stockfish |
| Custom time | yes | yes | |
| Opening choice, list and search | yes | yes | opening |
| Opening choice, nothing found | yes | yes | |

### Game

| Screen or state | Phone | Mac | Picture |
|---|---|---|---|
| Your move | yes | yes | game |
| Computer thinking | yes | yes | |
| Piece picked up, legal squares | yes | yes | game-picked |
| Piece being dragged | yes | yes | |
| Check | yes | yes | game-check |
| Promotion strip | yes | yes | game-promotion |
| Hint | yes | yes | game-hint |
| Looking back at an earlier move | yes | yes | game-back |
| Typed move and move list | no | yes | game |
| More menu | yes | yes | |
| Resign confirmation | yes | yes | game-resign |
| Start again confirmation | yes | yes | |
| Over by resignation | yes | yes | game-over |
| Over by checkmate | yes | yes | game-mate |
| Draw, and loss on time | yes | yes | |
| Last ten seconds on the clock | yes | yes | |
| Opening name in the header | yes | yes | game |

### Puzzles

| Screen or state | Phone | Mac | Picture |
|---|---|---|---|
| Puzzles home | yes | yes | puzzles |
| Starting rating question | yes | yes | puzzle-start |
| A puzzle | yes | yes | puzzle |
| Solved, with rating change | yes | yes | puzzle-solved |
| Wrong move | yes | yes | puzzle-missed |
| Solution being shown | yes | yes | |
| Set of ten finished | yes | yes | |
| Puzzles from your games, and missed ones | yes | yes | |
| Puzzles couldn't be read | yes | yes | |

### Games

| Screen or state | Phone | Mac | Picture |
|---|---|---|---|
| Empty | yes | yes | games-empty |
| List with search and filters | yes | yes | games |
| No game matches | yes | yes | |
| Row menu | yes | yes | |
| A saved game | yes | yes | game-saved |
| A saved game that has a review | yes | yes | game-reviewed |
| Delete confirmation | yes | yes | |
| Recently Deleted | yes | yes | deleted |
| Recently Deleted, empty | yes | yes | |
| Import: file picker | yes | yes | |
| Import: which player are you, with faults | yes | yes | import |
| Export: file saver | yes | yes | |
| Damaged library, and library from a newer version | yes | yes | trouble-damaged, trouble-newer |

### Review

| Screen or state | Phone | Mac | Picture |
|---|---|---|---|
| Progress, with stop and continue | yes | yes | review-running |
| Summary | yes | yes | review-summary |
| Key moment | yes | yes | review-moment |
| Key moment answered | yes | yes | review-answer |
| Key moment tried | yes | yes | review-tried |
| No move stands out | yes | yes | |
| All moves | yes | yes | review-moves |
| Your own line, with remove | yes | yes | review-line |
| Engine lines | yes | yes | review-moments, review-moves |
| Advantage graph | yes | yes | review-summary |

### Analysis, progress and the rest

| Screen or state | Phone | Mac | Picture |
|---|---|---|---|
| Analysis board | yes | yes | analysis |
| Position set-up | yes | yes | setup |
| Position as FEN, and a wrong one | yes | yes | analysis-fen |
| Add to Games | yes | yes | analysis-add |
| Progress, empty | yes | yes | progress-empty |
| Progress | yes | yes | progress |
| Progress couldn't be read | yes | yes | |
| Chess clock, running and flag fallen | yes | no | clock |
| Chess clock, choose times | yes | no | clock-times |
| Chess clock, start again confirmation | yes | no | |
| Scan: offer and license | yes | no | scan-offer |
| Scan: downloading | yes | no | |
| Scan: camera, refused, stopped | yes | no | scan-camera, scan-refused, scan-stopped |
| Scan: check the position | yes | no | |
| Link: looking, pairing, refused, nearby, invited | yes | yes | link-looking to link-invited |
| Link: game, connection lost | yes | yes | link-game, link-lost |
| Link: draw offered, resign, versions differ | yes | yes | |
| Settings | yes | yes | settings |
| About and licence texts | yes | yes | about |
| Menu bar | no | yes | |
| App icon and launch screen | yes | yes | |

"Board and checks" on Play and the Test menu exist only in `MateoTest`. They aren't part of the redesign.

## Why it feels flat

1. **One tone everywhere.** Page, trays, rows and buttons are the same pale mauve at nearly the same lightness. Nothing is near and nothing is far. Dark is the same picture turned down.
2. **No moment looks different from any other.** Check is a thin red frame on one square. Checkmate is a tipped king and "Wins by checkmate" in small grey type. A win, a loss and a resignation look alike. A brilliant move in review is a small disc.
3. **The turn is barely marked.** "Light shows whose turn" arrives as a faint cream wash on one tray.
4. **The iPhone game screen is mostly leftover space.** About a fifth of the screen above the opponent is empty but for the opening name, and another band is empty under the buttons. The board and the two trays don't feel like one instrument.
5. **Play reads as a settings list.** A small picture of a board, then rows with icons and chevrons.
6. **Every secondary screen is a column of pills.** New game, import, set-up, scan, link and Settings are the same stack of rounded rectangles. They could belong to any app.
7. **The Mac is the phone, spread out.** A board, a narrow column, a thin sidebar, and large blank areas (the link lobby, Games with nothing chosen, Progress).
8. **Controls are quiet to the point of absence.** Take back, Hint and More are three small icons with captions.
9. **The move ruler looks like a barcode.** It says nothing about the game it measures.
10. **The words are flat too.** "Reviewing your game", "Looking closer at the key moments: 0 of 6." set small, with nothing to watch.

## Where it fell short of the drawings

| Drawing | Built app |
|---|---|
| Sculpted pieces with crisp edges and a brass foot | At 44 to 49 points the sculpting turns soft. King, queen and bishop differ only in their tips |
| Ivory and plum pieces stand out from the squares | Ivory on the light square and plum on the dark square both separate weakly, more so in Dark |
| Leather with a visible grain | The grain reads as image noise at this size |
| Trays with depth and a lit edge | Flat bands with hard edges |
| Captured pieces readable | Tiny pale ghosts beside the clock |
| Key moment: a large graph, a full sentence and two numbered points | Three words ("Wins two pawns."), three engine lines in very small type, and a graph less than half as tall |
| Key moment in the drawing uses a peacock tint for a fine move | The same brass-brown tint as any last move |
| Play: one clear "Your move" with Continue, then three rows | A bin icon between them, text that wraps, older games pushing the rows under the tab bar |
| Its own tab bar icons | A generic checkerboard and bars |

## Layout faults seen on the way

These are faults of layout. The redesign lays these screens out again, so each is fixed there and checked against this list.

1. iPhone Play and Progress: content runs under the tab bar.
2. Mac, saved game with a review: the board shrinks to a thumbnail and the counts are cut off below "Mistake".
3. Mac, All moves: the move list is cut through under the engine lines, and the graph's value flag covers a move.
4. Mac Play column: "Your move" breaks into two lines beside Continue.
5. Mac set-up: the board has no frame, unlike every other Mac board.
6. Mac sheets (Add to Games, import, starting rating): oversized buttons and fields in a plain system box.
7. A key moment with nothing to say leaves the whole column empty but for the move.
8. iPhone key moment: the second numbered point is cut off under the buttons.
