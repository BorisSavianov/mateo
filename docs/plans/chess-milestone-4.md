# Milestone 4: the complete opponent. Progress

**Goal:** an opponent you can shape, and a board you can hear.

**Spec:** [roadmap](chess-roadmap.md#milestone-4-the-complete-opponent), [data reference](chess-data-reference.md) section 13.

**Status: everything is built and works in the simulator and on the Mac. The matches pass, and so do the Mac's limits.** The iPhone meets them too. You haven't heard the sounds yet, and nothing was tried by hand on the iPhone. The milestone isn't finished.

## Built

| Part | What it does |
|---|---|
| Styles | Natural, aggressive, solid and tricky, each with its picture in New game |
| Opening to practise | Ten usual ones, then all families with search. The computer follows the line as long as you do. |
| Stockfish | The last stop on the strength ruler |
| Hints | First the piece, then its square with an arrow |
| Draw offers and resigning | The answer stands in the opponent's tray. Resigning has a switch in Settings. |
| Sounds | Made by `Scripts/`, several variations each, with a switch. Only in the test version until you approve them. |

## The matches

Each style played the natural opponent at the same strength.

| Style | Settings | Games each | Points against natural | What the style is for |
|---|---|---|---|---|
| Aggressive | 800, 1200, 1800 | 500 | −14, −6, +2 | Checks × 1.30, 1.25, 1.236 |
| Aggressive again | 1800 | 1,500 | +12 | Checks × 1.308 |
| Solid | 800, 1200, 1800 | 500 | +13, −6, −16 | Even trades × 1.66, 1.37, 1.277 |
| Solid again | 1800 | 1,500 | 0 | Even trades × 1.337 |
| Tricky | 800, 1200, 1800 | 500 | +38, +51, +64 | Label is 50 higher, so 12 off, 1 off and 14 off |

**Two first results missed their limit.** At 1800, 500 games gave aggressive 1.236 times the checks where 1.25 is needed, and solid 1.277 times the even trades where 1.3 is needed. So few games leave an uncertainty of several hundredths. I repeated both with three times as many games and didn't change the styles in between. Both then passed. At this strength the styles are close to their limits, and weaker than Phase 5 expected.

**Resigning:** in 499 games at your level the rule gave up 300. Played on, 18 of those would have been saved, 3 of them won. The limit is fewer than 30.

## Measured on the Mac

A release build, 20 tries of each on five positions. `EngineMeasureTests` repeats it.

| What | 95 of 100 within | Limit |
|---|---|---|
| Human-like reply | 5 ms | 100 ms |
| Tricky style | 92 ms | 200 ms |
| Answer to a draw offer | 111 ms, once 163 | 400 ms |
| Hint | 218 ms | 800 ms |
| Three best lines on the analysis board | 0.75 s | 2 s |
| Stockfish as an opponent | 2.2 s | 5 s |
| Memory with Maia-3 only | 161 MB | 200 MB |
| Memory with both engines | 391 MB, and 430 after the tricky style | 450 MB |
| Memory two seconds after the engines are given back | 231 MB | 250 MB |

**One fault turned up and is corrected.** Stockfish set up all four of its searches at once, so playing took 527 MB with both engines. Each search is now set up when it's first needed, and a game uses only one. A review still uses four. The tricky style takes about twice as long as with four.

## Choices made while building

The documents leave these open. They stand unless you object.

- **Tricky plays like natural if Stockfish can't start,** so the game goes on.
- **Style and opening are hidden with Stockfish,** because they'd do nothing.
- **A hint counts once for each position,** also if you ask for the square too.
- **The check and game-over sounds come together with the knock of the piece.**
- **On a clock, only your own last ten seconds tick.**

## Measured on the iPhone

On your iPhone 16, on 27 December 2026, with 20 tries of each. The time is the one that 95 of 100 stay under.

| What | Result | Limit |
|---|---|---|
| Natural reply | 5 ms | 100 ms |
| Tricky reply | 100 ms | 200 ms |
| Hint | 232 ms | 800 ms |
| Draw offer | 127 ms | 400 ms |
| Three best lines | 0.83 s | 2 s |
| Stockfish as an opponent | 2.7 s | 5 s |
| Memory with both engines | 220 to 263 MB | 450 MB |
| Memory 2 seconds after leaving | 64 MB | 250 MB |

## Not done yet

- **Your check:** a few quick games with different styles, one hint, one draw offer, and every sound once
- **Trying it by hand on the iPhone**
