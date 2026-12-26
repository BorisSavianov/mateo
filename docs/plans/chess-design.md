# Chess app: design

Status: you approved the look on 2026-12-25 (D-020 to D-024). You accepted the finer details below by starting Phase 4 (D-025). Phases 5 and 8 added a few things that aren't drawn yet ([Phase 5](#added-in-phase-5), [Phase 8](#added-in-phase-8)).

Every screen is on the [design canvas](https://claude.ai/artifact/1ytRWyMCV8F62oQppYPd59), with copies in [docs/design/screens](../design/screens/). IDs such as D-006 refer to the [decision log](chess-decision-log.md).

## Idea

A travel chess set in a leather case: mulberry leather, ivory and plum lacquer, brass feet. The board is the only rich thing on screen. Everything around it is flat, quiet and plainly worded.

Five rules settle most questions:

1. **The board says it first.** A move's label, its reason and the better line appear on the squares, then in words.
2. **Light shows whose turn it is.** The side to move is lit. The other side is in shade.
3. **Nothing interrupts.** Results, hints and errors appear where you are already looking, never in a pop-up over the board.
4. **Each device has its own layout.** The iPhone is built for one thumb and the Mac for a desk. The board, colours and words are the same.
5. **Colour never works alone.** A shape, a sign or text always says the same thing.

## Colour

The app follows the system's light or dark setting. There is one board design and no theme picker in 1.0 (D-023).

| Role | Light | Dark |
|---|---|---|
| Page | `#EFEAEC` | `#21121A` |
| Main text | `#2B1720` | `#FFF6E8` |
| Reading text | `#3B2730` | `#F3E6DE` |
| Secondary text | `#5F4954` | `#C3ACB5` |
| Main button | `#6D3A4B`, white text | `#8F5469`, white text |
| Other buttons | `#DDD0D6` | `#4B2F3B` |
| Side to move | white to `#F3E3CC` | `#8F5469` to `#4B2937` |
| Side waiting | `#D3C5CC` | near black |
| Dark squares | `#875064` | `#724254` |
| Light squares | `#C9ABB1` | `#AE8D96` |
| Marks on the board | brass `#EDB650`, edge `#3A1A28` | the same |

**High contrast** uses squares of `#9C5F75` and `#F6EEEF`, drops the leather grain and shading, and outlines every piece. It turns on with the system's Increase Contrast setting, or by hand in Settings.

[Light, dark and high contrast](../design/screens/BoardModes.webp)

## Type

- **Futura Medium** for names, titles, clocks, moves and buttons. **SF Pro** for everything you read.
- Both come with macOS and iOS, so the app bundles no fonts.
- All of Futura's digits are equally wide, so a running clock doesn't jitter.
- Default sizes in points: clocks 38, screen titles 32, move titles 23 on iPhone and about 30 on the Mac, buttons 17, reading text 16 to 18, captions 13 to 15, tab labels 12. All of them follow Dynamic Type.
- Moves use letters, such as Nxb5, because Futura has no chess symbols.
- The app's wording is US English in sentence case (A-010).

## Board and pieces

- You look straight down at the squares but see the pieces from 30° above, lit from the upper left. Squares stay exact to press while the pieces look solid.
- Pieces are ivory or plum lacquer on a brass foot, which is the travel set's magnet. They stay upright when the board turns.
- Squares are plain leather, with no wells or circles.
- On the Mac the board sits in a leather frame with a brass line, and the coordinates are on the frame. On the iPhone it runs edge to edge, with coordinates in the corners of the outer squares.
- Claude modelled the pieces for this app, so no one else's licence applies. The images are in [docs/design/pieces](../design/pieces/), with the drawing program that made them.

### Marks on the board

| Moment | How it looks |
|---|---|
| Last move | Both squares tinted brass |
| Piece picked up | It lifts, its shadow grows and its square turns brass |
| Square it can go to | Small brass diamond |
| Piece it can take | Brass frame around the square |
| Check | The king's square turns red, with a double frame |
| Promotion | A strip of four pieces opens over the file, queen first |
| Checkmate or resignation | The beaten king is laid on its side |
| Move being explained | Brass arrow under the pieces |
| Reason 1, 2 or 3 | Ivory tab on the square, matching the number in the text |

[Check, promotion and checkmate](../design/screens/BoardStates.webp)

### Pins in reviews

A pin sits on the top right corner of the square a piece moved to (D-021). An ordinary good move gets none. The [data design](chess-data-design.md#labels) has the rule for each label.

| Label | Shape | Sign | Colour |
|---|---|---|---|
| Brilliant | Sunburst | !! | Peacock `#0E6E7A` |
| Strong | Round | ! | Peacock `#0E6E7A` |
| Best | Round | Check mark | Green `#4F7F46` |
| Opening | Round | Open book | Ivory `#F1E6D2` |
| Inaccuracy | Diamond | ?! | Yellow `#E6B63E` |
| Mistake | Diamond | ? | Orange `#CC5A22` |
| Blunder | Octagon | ?? | Red `#B0202F` |
| Missed win | Round | Ring | Plum `#5E3243` |

[Pieces and pins](../design/screens/PiecesPins.webp). The pins are also saved as drawings in [docs/design/pins](../design/pins/).

### Advantage graph

The graph shows each side's winning chances, so it stays readable when the score is lopsided. A tag gives the engine's score in pawns. Plus means White is ahead, whichever colour you play (D-022). Pins mark the key moments, and "White ahead" and "Black ahead" label the two halves where there is room.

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
| [Play](../design/screens/HomePhone.webp) | Opens on your unfinished game, one press from continuing |
| [New game](../design/screens/NewGame.webp) | Strength, style, colour, time and opening on one screen, with fair defaults |
| [Playing](../design/screens/PhonePlay.webp) ([light](../design/screens/PhonePlayLight.webp), [sideways](../design/screens/PhoneLandscape.webp), [smallest iPhone](../design/screens/PhoneSmall.webp)) | Full-width board, lit side, time line, captured pieces, ruler |
| [Puzzles](../design/screens/PuzzlesHome.webp) and [a solved puzzle](../design/screens/Puzzle.webp) | The next position is already on the board. The rating moves along a ruler. |
| [Review summary](../design/screens/SummaryPhone.webp) and [key moment](../design/screens/PhoneReview.webp) ([dark](../design/screens/PhoneReviewDark.webp)) | Summary first, then key moments or all moves (D-016) |
| [Games](../design/screens/GamesPhone.webp) | Each game shows its own small advantage graph |
| [Progress](../design/screens/ProgressPhone.webp) | Rating, practice days and themes, without streaks |
| [Chess clock](../design/screens/ClockPhone.webp) | Two halves, the running one lit |

- The board is as wide as the screen, so its squares are at least 46 points wide, or 44 sideways.
- Everything you press during a game is below the board, within reach of one thumb.
- On the smallest iPhone everything still fits, with slimmer trays and no opening name.
- The iPhone Duo is an exception. Closed, its screen is 466 by 678 points, and a full-width board would leave too little room for the trays and buttons. There the board shrinks to fit (A-014). This isn't drawn yet.

## Mac screens

| Screen | What it does |
|---|---|
| [Key moment](../design/screens/MacReview.webp) | Board with its pin and arrows, the reason beside it, the graph below |
| [All moves](../design/screens/MacMoves.webp) | The engine's best lines, the move list with your variations, and the graph |
| [Games](../design/screens/MacGames.webp) | Library and review summary side by side |
| [Playing your iPhone](../design/screens/MacPlay.webp) | Board, both clocks and the move list |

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
- **At the end** the trays give the result, and Review and Play again replace Take back and Hint. Nothing opens by itself.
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

## Motion

Nothing moves while you think, and no animation holds you up: you can pick up a piece before the last one has landed. Durations are starting points to tune on your devices.

| Moment | What you see | With Reduce Motion |
|---|---|---|
| Opponent's move | The piece slides and sets down, 0.2 to 0.35 s by distance | It fades from one square to the other |
| Capture | The taken piece fades as the other lands, then appears in the tray | The same, without the slide |
| Turn changes | The light moves to the other side, 0.35 s | The brightness changes at once |
| Pin in a review | It drops onto the square once, 0.25 s | It appears |
| Arrow | It grows from start to end, 0.25 s | It appears |
| Checkmate | The king tips over, 0.6 s | The king is shown lying down |
| Starting from Play | The small board grows into the playing board | Cross-fade |
| Switching review tabs | The board stays still and only the text changes | The same |

## Sound and haptics

Sounds are lacquer on leather with a magnet's click. Each has a few variations, so repeated moves don't sound mechanical. They follow the iPhone's silent switch and never stop your music. Sound and haptics have separate switches in Settings.

| Moment | Sound | iPhone haptic | Mac trackpad |
|---|---|---|---|
| Pick up | None | Selection tick | None |
| Dragging onto a legal square | None | Selection tick | Alignment |
| Set down | Soft knock and click | Light tap | Level change |
| Capture | The same, plus a lower knock | Medium tap | Level change |
| Check | One low brass note | Warning | None |
| Game over | Two soft brass notes | Medium tap | None |
| Puzzle solved | One clear brass note | Success | None |
| Wrong puzzle move | Dull thud | Light tap | None |
| Last ten seconds | Quiet tick each second | None | None |

macOS offers apps only three trackpad patterns, so the Mac uses two of them sparingly. No sounds exist yet. Each one must be made for the app or free to redistribute (D-001).

## Empty, loading and error states

| State | What you see |
|---|---|
| First start | Play, with the pieces set up and New game as the main button. The app asks nothing first. |
| [No games yet](../design/screens/EmptyGames.webp) | What will appear here, and two ways to start |
| No puzzles from your games | "Nothing waiting. Wins you miss will show up here after a review." |
| [Review in progress](../design/screens/Reviewing.webp) | The graph grows move by move, and key moments open as soon as they're found |
| Review stopped early | What's finished stays usable: "Stopped at move 23", with Continue |
| Opponent thinking | Its side is lit and says "Thinking" |
| [Other device out of reach](../design/screens/LostLink.webp) | Clocks stop, the game is saved, and you can finish later |
| PGN file partly unreadable | "11 of 12 games added. Game 3 has an illegal move at move 14." |
| iCloud unavailable | One line in Settings and the Mac sidebar: "Not syncing. You're signed out of iCloud." |

## Added in Phase 5

These follow from the [data design](chess-data-design.md) and use the existing lists, sheets and lines of text. They aren't on the canvas yet.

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

These come from the [specification](chess-specification.md#new-in-this-specification) and aren't drawn yet. You accepted the A-numbers by approving the specification (D-049).

| Where | What |
|---|---|
| Analysis board | A switch for the engine's score and three best lines, off at first (D-048) |
| Chess clock | It pauses when you leave the app (D-047), and keeps the screen on while it runs (A-039) |
| New game | Stockfish as the last stop on the strength ruler, and style descriptions that promise only what was measured (A-038). The list under "Other" (A-037). |
| Settings | An About page with version, licences and the dedication (D-046) |
| Chess clock | At zero both sides stop, and the one that ran out is marked. Its settings offer the times of a new game. Reset asks once while a game is running. (A-039) |
| Play | Every unfinished game, each with "Delete" (A-042) |
| Mac windows | Several windows, but the same game only once (A-043) |
| Progress | The strength estimate as a range, not the single number on the drawing |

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

- **Contrast:** measured on all 24 finished screens against the pixels behind each word. The lowest is 4.6:1.
- **Squares:** light against dark squares is 3.0:1 in Light and 2.7:1 in Dark, which is soft on purpose. High contrast raises it to 4.3:1.
- **Fit:** the game screen fits the iPhone SE, the smallest screen iOS 27 supports, at 375 by 667 points.
- **Fonts:** Futura is present in macOS 27.4 and in the iOS 27.3 simulator.
- **Chess:** the two games shown are real, every move is legal, and the scores and lines come from Stockfish through Lichess.
- **Sample figures:** ratings, practice days, theme results, the other games in the list and "about 1 in 9 players" are invented.

Not checked yet:

- Nothing has run on a device. Motion, sound and haptics are only described.
- The largest text sizes and the iPhone Duo haven't been drawn.
- Modelled pieces may be harder to tell apart at a glance than flat ones (R-007).
