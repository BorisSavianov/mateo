# Throwaway tests from the planning phases

These programs and results were made on 25 and 26 December 2026 to answer questions during planning. They aren't part of the app and won't become part of it. The [roadmap](../plans/chess-roadmap.md) uses some of them as a second opinion: the app's own code has to agree with them.

| Folder | What's in it | Used in milestone |
|---|---|---|
| `phase4/` | First tests with Stockfish and Maia-3, and the script that converts Maia-3 | 3 |
| `maia-answers/` | Positions and the original Maia-3's answers for them (23 million parameters) | 3 |
| `phase5/scripts/`, `scripts2/` to `scripts4/` | Labels, reasons, accuracy, styles, draw offers, puzzle rating, sync | 4, 6 to 10 |
| `phase5/link/` | Simulated games between the Mac and the iPhone | 11 |
| `phase5/results/` | `lines.json` holds the 120 real games with every score and line. `why.json` holds the labels and reasons. `offers2.json` holds the draw offers. | 4, 7, 8 |
| `phase5/reference-check/` | Recalculates the examples in the data reference, and checks the documents' links and numbers | All |
| `phase6/test-app/` | The app that measured speed, memory, battery and the link | 1, 2 |
| `phase6/measurements/`, `results/` | What it measured | Every limit |
| `phase8/` | Reasons for brilliant and strong moves (`good.py`, `goodwhy.py`, `good.json`), and the time for three best lines (`lines.py`) | 8 |

## What isn't here

- **Lichess's games of November 2026**, the first 60 MB of the monthly file from [database.lichess.org](https://database.lichess.org/). SHA-256 of that part: `addd5ee9c1bc25e56e39888089829986c0cd609fa7bd50fb601bfa4a275ab32b`. Lichess publishes its games as CC0.
- **Stockfish 19 with its network, Maia-3's weights and GRDB.** The research notes name their sources.
- **The large test databases** with 1,000 to 20,000 games. The scripts make them again.

The scripts contain fixed paths of a temporary folder. Change them before running anything.
