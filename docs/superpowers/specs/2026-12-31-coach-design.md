# Mateo 1.0.1: a better teacher

Status: approved by you on 2026-12-31.

## Intent

Mateo should teach, not only judge. When you try a move you learn what it was and why, you can ask for help a step at a time, your best moves are celebrated, and you see what you keep getting wrong.

## Goals

1. A tried move stays on the board, gets a name and a reason, and shows the reply.
2. Hints come in steps before the answer.
3. Brilliant and Strong moves get an animation, Brilliant the louder one.
4. Progress names the mistakes you repeat and takes you to them.
5. 1.0.1 (build 4) is installed on your Mac and iPhone, with your games intact.

**Not goals:** puzzles from every blunder, playing on from a review position, showing threats, warnings during a game, submitting to the App Store.

**Failure:** a lost or damaged game, a sentence that claims more than the board proves, a spoiled answer you didn't ask for, or an animation that holds up a press.

## Constraints

- No new stored fields. 1.0.0 and 1.0.1 read the same database and iCloud records.
- Test first. `Review` and `Training` import only `ChessCore`.
- Colours, sizes and durations come from `BoardUI/Design`.
- Reduce Motion, VoiceOver, the sound switch and the haptics switch are respected. No downloads.
- Work is committed on the local branch `coach-1.0.1`. Nothing is pushed or merged.

## 1. Tried moves

It applies in three places: Find a better move, your own moves under All moves, and a wrong puzzle answer.

**Names.** Winning chance lost against the best move: under 5 is Best (the first choice) or Good, from 5 Inaccuracy, from 10 Mistake, from 20 Blunder. These are the review's thresholds. At a key moment, finding the best move also earns Strong or Brilliant where the review's rules give it.

**Words.** The name, then whether it is better or worse than the move that was played, then the proven reason with numbered squares and arrows, as the review already writes it. The opponent's best reply is drawn as an arrow. Without a proven reason there is only the name and the reply. A reason that would name the better move keeps its sentences back until you ask.

**Find a better move.** A move losing under 5 counts as right, as now. Any other stays on the board until you press Take back (⌘Z on the Mac). The buttons are Take back, Hint and Show me.

**All moves.** A move of your own gets its pin, name and reason. You walk back with the arrows, as now.

**Puzzles.** The wrong move stays, with Take back and Show the solution. If the engine finds it as good as the answer, Mateo says it is also strong but not the move this puzzle is after. The attempt is recorded at the first wrong move, as now. If the engine can't run, it says "Not that one" with Take back.

## 2. Hints

One button that goes a step further on each press:

| Press | What you get |
|---|---|
| 1 | The idea, in words, with no square named |
| 2 | The piece to move, marked |
| 3 | The square, with an arrow |

Then Show me or Show the solution, as now. It appears in Find a better move, puzzles and games against the computer.

The idea is the first of these that the board proves: a forced mate; the pattern behind the best line (a fork, something unprotected, a trapped piece and so on); material to be won; one of your pieces in danger; a check. Otherwise it says the move is a quiet one. Puzzles from the collection use their stored theme.

**Cost.** In a rated puzzle the first hint counts as missed: the rating changes as for a wrong move and the puzzle returns in three days. In a game, the first hint marks the game as helped, as now. In a review it costs nothing.

## 3. Celebration

- **Brilliant:** the square floods vermilion, two rings cross the board, `!!` comes down large and lands on its corner, the board jolts, two taps and a new sound. About a second.
- **Strong:** one ink ring from the square, the `!` lands larger than now, one tap and the stamp sound.
- It plays when a review arrives at the move and when you find it in Find a better move. It never blocks a press.
- With Reduce Motion the square fades in and out, with no rings and no jolt.
- The new sound is synthesised by `Scripts/make-sounds.py`.

Strong stays the name for what you called "great".

## 4. What keeps happening

A new section in Progress, from your side of your last 30 reviewed games.

- Slips are grouped by their proven reason: each pattern, mates allowed and mates missed.
- A group appears once it has happened twice. The four largest are shown, each with its count and one sentence on what to check before you move.
- Pressing one lists the moments. Pressing a moment opens that review at that move.
- Slips without a proven reason are counted in one line, not guessed.
- It is worked out from stored reviews, away from the main thread. Nothing new is saved.

## Approaches

**Judging a tried move**

- **One judge, used in all three places, working when you try (chosen).** A check takes a fraction of a second and the reasons are the ones reviews already prove.
- **Judge every legal move during the review.** Instant answers, but reviews many times slower, and no help in puzzles.
- **Name the move without a reason.** Less to build, teaches much less.

**Recurring mistakes**

- **Work them out from stored reviews (chosen).** No new data, nothing to sync.
- **Keep a tally per game.** Faster to show, but a new field that 1.0.0 doesn't know.

## Testing

- `Review`: the names of tried moves, the idea hints and the grouping of mistakes, on fixed positions.
- `Training`: a hint decides a puzzle as missed, once.
- App: the states of Find a better move, puzzle sessions and game hints; screen tests for the new buttons.
- By hand: each part in the Simulator and on the Mac. Before installing, your Mac database is copied aside.

## Release

Version 1.0.1, build 4, with a changelog entry and decision D-083. Release builds go to `~/Applications` and your iPhone. Version 1.1 builds on top of this.

## Left to the building

Exact wording, the arrangement of buttons on small screens and the shape of the animation's curves.
