# Milestone 9: puzzles. Progress

**Goal:** practice that is never far too easy or too hard.

**Spec:** [roadmap](chess-roadmap.md#milestone-9-puzzles), [data reference](chess-data-reference.md) section 16, D-059.

**Status: the rating, the choice of puzzles, the sessions and the screens are built. The puzzles themselves are missing.** The Lichess collection is a download of 311 MB that needs your yes. Until then the tests use a few sample puzzles, and the milestone isn't finished.

## Built

| Part | What it does |
|---|---|
| `Training` | The rating, the choice of the next puzzle, sessions of ten, today's puzzle and the return of missed ones |
| `PuzzleCollection` | Reads the collection from the app's own file, and finds puzzles by rating and theme |
| Puzzles | The next ten, today's puzzle, those from your own games, and missed ones |
| The puzzle | The board, the rating moving along its ruler, the theme once it's solved |

## Choices made while building

The documents leave these open. They stand unless you object.

- **The first time, you choose a starting rating** from 400 to 2000 in steps of 50. It suggests 1000. Puzzles from your own games don't ask, because they don't count for the rating.
- **A wrong move goes back and you can try again.** The attempt counts as missed, once.
- **A puzzle solved after a miss says "That's it".**
- **Today's puzzle can be done once.**
- **The ten that were chosen stay** until you try one of them. After a session, "Ten more" chooses new ones.
- **Without the collection,** only your own games and missed puzzles are listed.
- **⌘1 to ⌘4 from a game keep it for later,** as Finish later does.

## Not done yet

- **The collection:** permission, download, building the file, and playing through all 150,000 solutions with the app's own rules
- **The list of daily puzzles,** which can never change after 1.0
- **The limit for the next puzzle,** which needs the whole collection
- **Your check:** a session of ten on the iPhone, today's puzzle on the Mac, and the same rating on both afterwards
