# Milestone 3: a whole game. Progress

**Goal:** you can play the computer from the first move to the result, and nothing you do loses the game.

**Spec:** [roadmap](chess-roadmap.md#milestone-3-a-whole-game), [architecture](chess-architecture.md), [data reference](chess-data-reference.md).

**Status: only the first part exists.** It was started on 26 December 2026, while a long iCloud measurement of milestone 2 was running. It's on the branch `milestone-3`, cut from `milestone-2`, which isn't accepted yet. Nothing here is on a screen, and the app doesn't use it yet.

## Built

| Part | What it does |
|---|---|
| `TimeControl` | The approved times, custom ones up to 3 hours and 60 seconds a move, and PGN's notation |
| `GameEvent` | Moves, takebacks and ends, written as in the data reference |
| `GameState` | One value for the whole game, with both clocks. It reads back from its saved form and refuses a damaged one. |
| `GameSession` | Turns, saving before the reply is asked for, pace, takebacks, resigning, leaving and coming back, time running out |

The opponent, the store and the timer are only interfaces so far. The tests bring their own.

## Choices made while building

The documents leave these open. They stand unless you object.

- **The first move is free in every game,** as the data reference says for games between your devices. The clocks start after it, and it brings no increment.
- **The search is part of the natural pace.** If the wait is 2.9 seconds and the search takes 1, the reply comes after 2.9.
- **Sleep costs nobody time.** The timer stands still while the device sleeps.
- **A takeback on your turn takes back two half-moves,** and one while the computer is thinking. If the computer began, its first move can't be taken back.
- **If the computer gives no legal move,** the game says so and can ask again.

## Not started

- Maia-3 as the opponent, and the rule for when it's far ahead
- The database, with its copies, a full device and a damaged file
- The list of opening names
- All screens, and Settings
- "Start again" and the list of unfinished games, which need the database
- Every measurement and your check

## Waits for milestone 2

- **Leaving the app with the engines open:** the memory remedy works on the iPhone, but you haven't decided on its limits yet.
- **The parts of the database that sync:** the iCloud measurement is still running.
