# Chess app: design

Status: the look was replaced on 2026-12-27 by "Double bang" (D-065), which is described in [redesign/design.md](../design/redesign/design.md): principles, colour, type, space, light, motion, sound, haptics, pieces, board, marks, pins and the icon. This document says what each screen does and how you work it. IDs such as D-006 refer to the [decision log](chess-decision-log.md).

The first look (D-020 to D-025) and its drawings are in the repository's history.

Four rules about behaviour settle most questions:

1. **The board says it first.** A move's label, its reason and the better line appear on the squares, then in words.
2. **Nothing interrupts.** Results, hints and errors appear where you are already looking, never in a pop-up over the board.
3. **Each device has its own layout.** The iPhone is built for one thumb and the Mac for a desk. The board, colours and words are the same.
4. **Colour never works alone.** A shape, a sign or text always says the same thing.

## Navigation

| Place | What's there |
|---|---|
| Play | Your unfinished games with the latest first, a new game, a game against someone on your other device, and the chess clock (iPhone) |
| Puzzles | The next ten, today's puzzle, positions from your own games, and puzzles you missed |
| Games | Every finished or imported game, with search, and Recently Deleted at the end. The + menu imports a PGN file, scans a board (iPhone) or sets up a position. |
| Progress | Puzzle rating, days you practised, results by theme, and the quiet strength estimate |

- **iPhone:** these are four tabs. **Mac:** they are in the sidebar, with the analysis board and PGN import below them.
- Games, puzzles and reviews take over the whole screen or window. A close button on the iPhone, or a back button on the Mac, returns you.
- **One exception:** a game on the iPhone has no close button, so you can't leave by accident. "Finish later" is under More.
- Settings is the gear on the iPhone's Play tab, and the usual Settings window on the Mac.

## iPhone screens

| Screen | What it does |
|---|---|
| Play | Opens on your unfinished game, one press from continuing |
| New game | Strength, style, colour, time and opening on one screen, with fair defaults |
| Playing | Full-width board, a band for each player with the clock and what they've taken, and the ruler. Sideways and the smallest iPhone are laid out too. |
| Puzzles and a puzzle | The next position is already on the board. A solved puzzle moves your rating along a ruler. |
| Review summary and key moment | Summary first, then key moments or all moves (D-016) |
| Games | Each game shows its own small advantage graph |
| Progress | Rating, practice days and themes, without streaks |
| Chess clock | Two halves, the running one solid vermilion |

- The board is as wide as the screen, so its squares are at least 46 points wide, or 44 sideways.
- Everything you press during a game is below the board, within reach of one thumb.
- On the smallest iPhone everything still fits, with slimmer bands.
- The iPhone Duo is an exception. Closed, its screen is 466 by 678 points, and a full-width board would leave too little room for the bands and buttons. There the board shrinks to fit (A-014).

## Mac screens

| Screen | What it does |
|---|---|
| Key moment | Board with its pin and arrows, the reason beside it, the graph below |
| All moves | The engine's best lines, the move list with your variations, and the graph |
| Games | Library and review summary side by side |
| Playing your iPhone | Board, both clocks and the move list |

- The board takes all the height it can. The column beside it stays between 360 and 460 points wide.
- The smallest window is 960 by 640 points, which leaves a 520-point board.

## How it works

### Moving

- Press a piece and then a square, or drag it. A dragged piece floats above your finger so you can see where it will land.
- An illegal move puts the piece back, with no error message.
- On the Mac you can also type a move, such as Nf3, and press Return.

### During a game

- **Take back** undoes your last move and the reply.
- **Hint** first shows which piece to move. A second press shows where.
- **Looking back** with the ruler or arrow keys leaves the game as it is. One press returns to the current position.
- **More** holds turning the board, offering a draw, resigning, starting again and finishing later. Resigning and starting again ask once.
- **At the end** the bands give the result, and Review and Play again replace Take back and Hint. Nothing opens by itself.
- **Against your other device** there are no takebacks or hints. The invitation appears on its Play tab, with the time and colours, to accept or decline.

### Reviewing

1. A key moment shows the move you played, its pin and, if the app can prove it, why it was good or bad. The sentences on the drawn screens are examples.
2. **Find a better move** puts the position back and lets you try on the board as often as you like.
3. **Show me** plays the better line, with arrows.

In All moves, pointing at a line shows its first move as an arrow. Pressing it plays the line on the board. Any move you make starts a variation, written under the move it branches from.

### Mac shortcuts

| Keys | Action |
|---|---|
| ← → | Back or forward one move |
| ↑ ↓ | Previous or next key moment |
| Space | Play the best line |
| ⌘Z | Take back |
| ⇧⌘H | Hint |
| ⌘R | Turn the board |
| ⌘C | Copy the position (FEN) |
| ⌘N, ⌘O, ⌘F | New game, import a PGN file, search games |
| ⌘1 to ⌘4 | Play, Puzzles, Games, Progress |

Swiping sideways with two fingers over the board or graph steps through the moves. Every action is also in the menu bar, and right-clicking a move or a game offers what applies to it.

## Motion, sound and haptics

The tables are in [redesign/design.md](../design/redesign/design.md#motion). Nothing moves while you think, no animation holds you up, and Reduce Motion replaces movement with fades. Sound and haptics have separate switches in Settings, follow the iPhone's silent switch and never stop your music.

## Empty, loading and error states

| State | What you see |
|---|---|
| First start | Play, with the pieces set up and New game as the main button. The app asks nothing first. |
| No games yet | `1.`, what will appear here, and two ways to start |
| No puzzles from your games | "Nothing waiting. Wins you miss will show up here after a review." |
| Review in progress | The graph grows move by move, and key moments open as soon as they're found |
| Review stopped early | What's finished stays usable: "Stopped at move 23", with Continue |
| Opponent thinking | The vermilion bar is on its side of the board |
| Other device out of reach | Clocks stop, the game is saved, and you can finish later |
| PGN file partly unreadable | "11 of 12 games added. Game 3 has an illegal move at move 14." |
| iCloud unavailable | One line in Settings and the Mac sidebar: "Not syncing. You're signed out of iCloud." |

## Added in Phase 5

These follow from the [data design](chess-data-design.md) and use the existing lists, sheets and lines of text.

| Where | What |
|---|---|
| Games | Recently Deleted, with the days left for each game and "Restore" |
| Games | A second version is named as such, next to the game it came from |
| Games | "I played White" and "I played Black" in a game's menu, for imported games and games between your devices |
| First import | "Which player are you?", with the names from the file and "Neither" |
| Analysis board | "Add to Games" asks for the two names and the result, all optional |
| Settings | "Computer can resign", off by default (D-036) |
| A game on the board | "Continued on your iPhone" when a longer version arrives from the other device |
| Games, two app versions | "1 game needs the newer version of this app." |
| An unfinished game with your other device | "Continue" sends an invitation to go on with it |
| A solved puzzle | The names of its patterns and the line. The sentence on the drawn screen is only an example, because the app writes one only where it can prove it. |

## Added in Phase 8

These come from the [specification](chess-specification.md#new-in-this-specification). You accepted the A-numbers by approving the specification (D-049).

| Where | What |
|---|---|
| Analysis board | A switch for the engine's score and three best lines, off at first (D-048) |
| Chess clock | It pauses when you leave the app (D-047), and keeps the screen on while it runs (A-039) |
| New game | Stockfish as the last stop on the strength ruler, and style descriptions that promise only what was measured (A-038). The list under "Other" (A-037). |
| Settings | An About page with version, licences and the dedication (D-046) |
| Chess clock | At zero both sides stop, and the one that ran out is marked. Its settings offer the times of a new game. Reset asks once while a game is running. (A-039) |
| Play | Every unfinished game, each with "Delete" (A-042) |
| Mac windows | Several windows, but the same game only once (A-043) |
| Progress | The strength estimate as a range, not a single number |

These states were missing:

| State | What you see |
|---|---|
| Progress without data | What will appear here, and after how many puzzles or games |
| Camera refused | Why scanning needs it, and a button to the right setting. Setting up the position by hand still works. |
| Scanning model not downloaded | Its size, and a button to download it. After a failure: "The download stopped", with Try again. |
| No board found in the photo | "No board found. Try again with the whole board in the picture." |

## Accessibility requirements

1. Text has a contrast of at least 4.5:1. Large text and symbols have at least 3:1.
2. Every button and square has a pressable area of at least 44 by 44 points on the iPhone, even where it is drawn smaller.
3. Text grows to the largest accessibility size. During a game the board keeps its size, and the ruler and then the captured pieces move under More. In a review, the text scrolls below the board.
4. VoiceOver reads each square, such as "e5, your knight", and announces moves in words, such as "Bishop to d6, check". A rotor lists legal moves and captures. The advantage graph is also an audio graph.
5. Voice Control accepts square names. The Mac app works fully from the keyboard.
6. Reduce Motion, Increase Contrast, Differentiate Without Color and Bold Text are respected.
7. Sound and haptics never carry anything the screen doesn't show.

## What has been checked

- **Contrast:** words are at least 4.5 to 1 against their grounds in Light, Dark and high contrast, and pieces and move targets at least 3 to 1 against both squares. Unit tests hold both to it.
- **Squares:** light against dark squares is 2.2 to 1 in Light and Dark, soft on purpose, so that the pieces are the strongest thing on the board. High contrast sets them further apart.
- **Chess:** the two games in the review tests are real, every move is legal, and the scores and lines come from Stockfish through Lichess.

Not checked yet for the new look: the pieces, haptics and sounds on your iPhone. [redesign/progress.md](../design/redesign/progress.md) says what else is open.
