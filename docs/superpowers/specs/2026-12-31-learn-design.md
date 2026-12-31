# Mateo 1.0.2: lessons and plans

Status: approved by you on 2026-12-31. Nothing is built yet.

## Intent

You manage openings. In the middlegame you're often unsure what to do: move a piece or a pawn, take space or build an attack. The same doubt follows you into the endgame. Mateo should teach that choice, in lessons and on your own games.

## Goals

1. A new **Learn** place with 12 short lessons, each played on the board.
2. In reviews and on the analysis board, **What's the plan?**: what is true on the board, and what the engine's best lines do about it.
3. A slip that today gets only the better line gets this reading without asking, with a link to the lesson that fits.
4. Endgame lessons end in practice: play the position out, or solve puzzles of that kind.
5. 1.0.2 (build 5) is installed on your Mac and iPhone, with your games intact.

**Not goals:** opening theory, a plan button during games or puzzles, a mined collection of drills, plan statistics in Progress, text written by a language model, Bulgarian (part of 1.1), the App Store.

**Failure:** a sentence that isn't true of the position, a lesson answer the engine rejects, a lost or damaged game, or a slower review.

## Constraints

- **Only what can be proved is said about your position** (D-015). Facts come from the board. Claims about a plan are claims about the engine's lines and are worded that way. General advice ("usually...") appears only in lessons.
- It builds on the finished 1.0.1: its judge of tried moves and its hints.
- No new database fields. Lesson progress is an entry in the synced settings, which older versions keep.
- Test first. Apart from the app, a module imports only `ChessCore`.
- Colours, sizes and durations come from `BoardUI/Design`. Reduce Motion, VoiceOver and larger text are respected. No downloads.
- Text is written as whole sentences, ready for translation.
- Work is on the local branch `learn-1.0.2`. Nothing is pushed or merged.

## 1. The reading

```
REVIEW · move 18, you played h3
The engine's best moves here are all piece moves.

 1  Your knight on b1 hasn't moved
 2  The c-file is open and no rook stands on it

Best line: Nc3, then Rc1. It brings the knight out
and puts a rook on the open file.
Lesson: Your idle piece
```

**When it speaks.** Only on quiet positions: not in check, no mate, and no material won or lost by the end of the best line (an even trade is quiet). Otherwise it says "Tactics come first here", and the review's reason does the talking. In a known opening position it says only that you're still in the opening.

**Facts** are seen from the side to move, and include the opponent's passed pawns, weak pawns and bare king. At most three show, those the plan uses first, each marked on its squares.

| Fact | What makes it true |
|---|---|
| Idle piece | A knight, bishop, rook or queen still on its starting square, or with no square to go to without being lost |
| Open or half-open file | No pawns on it, or only the opponent's |
| Passed pawn | No enemy pawn ahead of it on its file or the files beside it |
| Weak pawn | No own pawn on a neighbouring file, or a second pawn on its file |
| Outpost | A square in the other half that your pawn protects and no enemy pawn can ever attack |
| Space | You control clearly more squares in the other half |
| Pawn break | A legal pawn move that attacks an enemy pawn without losing material |
| Bare king | Pawns missing in front of a king, with more attackers than defenders next to it |
| King in the endgame | No queens, at most two pieces a side, and the king still on its back two ranks |
| Bishop pair | Two bishops against fewer |

**The plan.** The app takes the engine's three best lines, searched to 3,000,000 positions as key moments already are. A move counts as good when it is within 5 points of winning chance of the best, and "the engine's best moves" means the good ones among those three. King moves and castling count as piece moves; pawn captures as pawn moves.

- **Pawn or piece:** "The engine's best moves here are all piece moves", "...all pawn moves", or "Pawn and piece moves both work here". If your move was the other kind, it says so.
- **What the best line does,** within your first three moves in it: brings out an idle piece, takes an open file, makes a break, gains space, trades a piece (and which), pushes a passed pawn, brings the king in, or moves pieces next to the enemy king.
- If none of these fit, you see the facts alone. If the engine can't run, you see the facts and "The engine couldn't start."

**Where.**

- **Review:** a "What's the plan?" button on your own moves, in key moments and All moves. It opens by itself when the position is quiet, your move lost 5 points or more and the review has no proven reason.
- **Analysis board:** the same button, for the side to move.

Stored lines are used where the review has them. Otherwise the search runs when the reading opens. Nothing is added to the review, and nothing new is saved.

## 2. Lessons

| # | Lesson | Ends with |
|---|---|---|
| | **Middlegame** | |
| 1 | Nothing is hanging: what now? | |
| 2 | Your idle piece | |
| 3 | Pawns don't go back | |
| 4 | Pawn breaks | |
| 5 | More space, less space | |
| 6 | Open files | |
| 7 | Outposts and weak pawns | |
| 8 | Attack the king, or not yet | |
| 9 | Which pieces to trade | |
| | **Endgame** | |
| 10 | Wake your king | Play it out, pawn endgame puzzles |
| 11 | Passed pawns | Play it out, pawn endgame puzzles |
| 12 | Rook endgames | Play it out, rook endgame puzzles |

Each lesson has three or four sentences on the idea, then three to five positions, of two kinds:

- **Find the move.** You play. The move is named as in 1.0.1, and the lesson says why its answer fits. Another move within 5 points gets "Also good, but this lesson is after something else." Hints work as in 1.0.1.
- **Play it out.** Win or hold against Stockfish at full strength. A move that throws away the win (winning chance below 80) or the draw (below 30) is called out at once, with Take back. Each position states its goal, such as "Queen the pawn" or "Hold for 20 moves".

A setting named `lesson-` plus the lesson's name holds how many of its positions you've solved; the lesson is done when all are. There are no scores or streaks.

**Practice puzzles:** ten from the app's collection, of the lesson's theme and near your puzzle rating. They aren't saved and don't change your rating or history.

**Where it is:** a fifth tab on the iPhone and a sidebar row on the Mac, after Puzzles.

```
LEARN
 Middlegame
  done  Nothing is hanging: what now?
  2/4   Your idle piece
        Pawns don't go back
 Endgame
        Wake your king
```

Positions are composed for the lesson or taken from well-known games. The text is mine.

## 3. Parts

- `Review` gains the reading (facts and claims about lines), beside the 1.0.1 idea code.
- A new module, `Lessons`, holds the positions, answers, goals and text. It imports only `ChessCore`.
- The app gets the Learn screens, a lesson model and the reading panel.

## Approaches

**Advice on your games**

- **Rules only.** Instant and smallest, but textbook advice can be wrong for your position.
- **Rules checked against the engine (chosen).** It says only what the best lines do, so it is silent more often.
- **A mined collection of drills.** The most practice, but it needs a download, long engine runs and templated text.

An on-device language model writing the plans was ruled out: it can't prove what it says.

You asked for the best quality, so I chose the second, with three deep lines instead of the stored shallow one and an independent check.

## Testing

- `Review`: every fact and claim on fixed positions, with near misses, and silence on tactical positions.
- A second program, using python-chess, checks every fact and claim on real games, as the review's reasons are checked.
- `Lessons`: a test plays every lesson through with Stockfish. Each answer is within 5 points of the best, each stated fact is found, and each goal can be reached.
- App: the states of a lesson, progress saved once, and the reading opening only when it should.
- By hand: every lesson in the Simulator and on the Mac. Your database is copied aside before installing.

Tests can't show that an explanation teaches. You'll be the judge of that.

## Order of building

1. **Gate: the reading on real games,** before any screen, using the games in `docs/experiments`. It goes ahead if it has something to say about the plan on at least half of quiet slips, and a sample of 50 readings has no false sentence. Otherwise I come back to you. One search is also timed on your iPhone.
2. The reading in reviews and on the analysis board. It is useful on its own.
3. Learn, with both kinds of position.
4. The twelve lessons.
5. Practice puzzles, version, changelog, decision D-084 and installing.

## 1.0.2 and 1.1

My proposal, for you to confirm: 1.1's dates hold. 1.0.2 is built now; if it gets in the way of SharePlay by 17 January, it ships with the reading alone (steps 1 and 2) and the lessons follow later. Lessons that ship before 1.1 become part of its Bulgarian translation, which adds about 45 positions of text for you to read.

## Left to the building

Exact wording, the thresholds for "space" (set from the gate's games) and the arrangement on small screens.
