# Milestone 8: reviews, why. Progress

**Goal:** you learn something from every game, and the app never claims what it can't prove.

**Spec:** [roadmap](chess-roadmap.md#milestone-8-reviews-why), [data reference](chess-data-reference.md) section 15, [design](chess-design.md).

**Status: everything is built and works in the simulator and on the Mac.** You've gone through reviews on both devices and they work. Three whole reviews were measured there, see [milestone 7](chess-milestone-7.md). The milestone isn't finished.

## Built

| Part | What it does |
|---|---|
| `Review/Reasons`, `ReasonText` | The 15 patterns, each with the squares that prove it, and the sentences |
| `LineWalk`, `Variations` | Your own lines beside a game, saved in its record |
| `BetterMove` | "Find a better move": what counts as right, what you tried, and the answer |
| `EngineLines` | The three best lines for the position on the board |
| Key moments | The reason with numbered squares, "Find a better move", "Show me", "Play it out", and how often players at your level find the move |
| All moves | The move list with pins and your own lines, the engine's best lines |
| Analysis board | The switch for the engine, off each time |
| Ways in | After a finished game, from a saved game, and on the Mac the summary beside the list |

Moments you missed in your own games become puzzles when the review is closed.

## Tested

- **The second program found no false reason** in 1,660 slips and 108 brilliant or strong moves from real games. The app gives a reason for 824 of the slips and 67 of the good moves, and each was checked. In 18 cases the program saw the mate in the stored line but didn't search it in full.
- **How much gets a reason:** 71% of blunders, 45% of mistakes and 39% of inaccuracies. The test program had 74%, 46% and 40%. The app leaves out 27 slips the test program explained: in 24 the pieces never come to rest in the stored line, and in 3 the mate is too long to show. It explains none that the program didn't.
- **Screen tests** cover the whole walk, dark, the iPhone on its side, the largest text, finding a better move, your own line, and stopping and continuing. All pass Apple's accessibility check, with the exceptions below.
- **On the Mac,** pictures of each screen were checked. Nothing was operated by hand.

**Passed over in the accessibility check:**

- contrast on the dark page, which `ContrastTests` measures instead
- rows cut by the edge of a scrolling list, and words under the tab bar's glass
- a button that can't be pressed just now
- complaints without a name on the short list of moves, which come from rows cut in half
- the piece on a style's square, which the check takes for words

## Choices made while building

The documents leave these open. They stand unless you object.

- **A missed chance shows only the summary** until you've found it or asked for it.
- **At most three arrows,** and only from pieces that stand where they're shown.
- **The review's best move counts as right without a search.** The move you played never does.
- **How often a move is found is said in words,** not in per cent.
- **The best lines stay hidden** until you've answered.
- **Your own lines go at most six levels deep.**
- **A file's own comments inside its lines are exported** only while you haven't changed the lines there.
- **Pressing a line on the analysis board** plays its first move.
- **After a finished game Review stands first,** and nothing opens by itself.
- **Scores beside a line stand on a pale pill,** not the dark one that was drawn, which was too weak to read.
- **The review and a game share one Stockfish.** A game goes first.
- **From ten counted games on, a review takes your level from the app's own estimate,** unless you've entered a Chess.com rating.
- **A solved puzzle gets the tick of a best move** on the square of the last move.

## Added on 27 December

- **On the Mac you can type moves** in a review and in a game between your devices, as in every other game.
- **On a short screen** the list of moves always shows two rows, and the three tabs stay on one line. The closed iPhone Duo showed both faults.

## Not done yet

- **Your check:** the key moments of one of your Chess.com games. Is every reason true, and does it help?
- **Lines changed on both devices while offline,** with the real iCloud

**Measured on both devices:** a hint, which searches as "Find a better move" does, takes 0.22 s on the iPhone and 0.20 s on the Mac. The three best lines take 0.82 and 0.69 s, and a step 17 and 8 ms. All are within their limits.
