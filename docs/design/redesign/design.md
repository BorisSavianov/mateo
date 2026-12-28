# Mateo's design: double bang

Chosen on 27 December 2026 from [three directions](directions.md) (D-065). This document is what the app is built to. Where it and `chess-design.md` differ, this one counts.

## Idea

Chess already has a loud voice, `!! ! ?! ? ?? + #`, and Mateo speaks it very large. Everything else is paper, ink and a still position.

## Principles

1. **While you think, nothing moves and nothing shouts.** Paper, ink and the board.
2. **Moments are stamped.** Your turn, a check, a brilliant move and mate arrive large and hard, then settle.
3. **One colour means now.** Vermilion marks what to do next, or what has just happened. It decorates nothing.
4. **Flat and printed.** No shadows, gradients, textures, blur or glow. Weight does the work of depth: heavy type, thick rules, solid blocks.
5. **The board says it first**, and nothing ever opens over it.
6. **Colour never works alone.** A shape, a sign or words say the same thing.
7. **Each device has its own layout.** One thumb on the iPhone; a desk, pointer and keyboard on the Mac.

## Colour

Screens name roles, never values. The values follow Light, Dark and the system's Increase Contrast.

| Role | Used for | Light | Dark | High contrast, Light / Dark |
|---|---|---|---|---|
| `paper` | The page | `#ECEBE7` | `#101012` | `#FFFFFF` / `#000000` |
| `ink` | Words, rules, symbols | `#101012` | `#F2F1EC` | `#000000` / `#FFFFFF` |
| `soft` | Secondary words | `#55555A` | `#A8A8AB` | `#2E2E32` / `#D6D6D8` |
| `wash` | Fields and pressed things | `#DEDDD7` | `#232326` | `#E4E4E0` / `#1C1C1E` |
| `hot` | Act now, or it just happened | `#C52E13` | `#FF5836` | `#9E230E` / `#FF8266` |
| `onHot` | Words on `hot` | `#FFFFFF` | `#101012` | `#FFFFFF` / `#000000` |
| `squareLight` | Light squares | `#FAF9F4` | `#9DA397` | `#FFFFFF` / `#D5D9CF` |
| `squareDark` | Dark squares | `#A6AE9F` | `#62685E` | `#969E8E` / `#585E55` |

The squares are sage and paper: quiet enough that a heavy black or white piece is the strongest thing on the board, and unlike the brown, green or blue of other chess apps.

## Type

The system's own face, so nothing is bundled and Bold Text and Dynamic Type work as the system means them to.

- **The voice:** SF Compressed Black. Tall, narrow and loud, so a very large word still fits a phone.
- **Reading:** SF Pro at its normal width, in the system's text styles.
- Clocks and the largest numbers use equal-width digits. In words, digits keep their own widths.

| Role | iPhone | Mac | Used for |
|---|---|---|---|
| `shout` | 132 | 210 | `!!`, `??`, `#` |
| `headline` | 52 | 64 | "Your move.", "Mate." |
| `title` | 42 | 42 | A screen's name |
| `name` | 30 | 28 | Players, sections |
| `clock` | 40 | 44 | Their clock |
| `bigClock` | 76 | 104 | Your clock |
| `action` | 22 | 20 | Buttons |
| `body`, `note`, `small` | system | system | Everything you read |

Every role grows with Dynamic Type, without a ceiling: the largest follow the large title style, which grows least, and shrink rather than break a word. Sentence case throughout.

## Space, rules and shape

- Space comes in steps of 4, 8, 12, 16, 24, 32 and 48. The page's margin is 16 on the iPhone and 28 on the Mac.
- Rules are `ink`: 1.5 points between rows, 3 points round a block or above a section, and a 10-point `hot` bar for the side to move.
- Corners are square. The only rounded things are the system's own: the tab bar, menus, switches and sheets.
- A press target is at least 44 points.
- There are no cards. Sections are divided by rules, and lists are ruled rows. The one exception is the Settings window on the Mac, which stays the system's form.

## Light

There is none. No screen has a light source, a glow or a shadow. A piece in the air casts a hard, solid offset, as a misprinted second impression would.

## Motion

Nothing moves while you think, and nothing holds you up: you can pick up a piece before the last has landed. A tap or a move cuts short any stamp or flood.

| Moment | What you see | With Reduce Motion |
|---|---|---|
| A piece moves | It goes straight and stops dead, 0.14 to 0.22 s by distance | It fades from one square to the other |
| Capture | The taken piece is gone as the other lands, and appears by your name | The same |
| Your turn arrives | Your band floods `hot` at once, holds (0.7 s), then settles to paper with the hot bar (0.3 s). "Your move." stays in `hot` | The bar and words appear; no flood |
| Their turn | The hot bar crosses to their side of the board | It appears |
| Check | `+` is stamped on the king's square and in the band | It appears |
| Mate | The king topples (0.5 s). `#` is stamped, then "Mate." | The king is shown lying |
| A puzzle solved or missed | `!` or `?` stamped | It appears |
| A pin in a review | It is stamped onto the square and the heading (0.16 s) | It appears |
| An arrow | It grows from its start (0.22 s) | It appears |

A stamp starts large and lands at its size, like a rubber stamp: scale 1.6 to 1, no bounce. Nothing flashes more than once.

## Sound and haptics

Dry wood and one ringside bell. All sounds are calculated by `Scripts/make-sounds.py`, so they are the project's own.

| Moment | Sound | iPhone | Mac trackpad |
|---|---|---|---|
| Pick up | None | Selection tick | None |
| Onto a legal square | None | Selection tick | Alignment |
| Set down | A hard wood-block knock | Rigid tap | Level change |
| Capture | A slap, then the knock | Heavy tap | Level change |
| Check | A rim shot | Warning | None |
| `!!` or `??` shown in a review | A double stamp | Two rigid taps | None |
| Game over | The bell, struck twice | Heavy tap | None |
| Puzzle solved | One bell | Success | None |
| Wrong puzzle move | A muffled thud | Light tap | None |
| Last ten seconds | A sharp tick | None | None |

## Pieces

Heavy flat silhouettes on one plinth, drawn in code so they are sharp at every size. White is white with a thick ink edge. Black is solid, with a thin pale edge in Dark and high contrast. Each kind has one feature no other has, readable at 44 points:

| Piece | Its own feature |
|---|---|
| Pawn | A round head on a collar, and the shortest |
| Knight | A horse's head facing left, the only one that isn't symmetrical |
| Bishop | A pointed mitre with a slanting cut |
| Rook | Three square battlements |
| Queen | Five points, each tipped with a ball |
| King | A tall cross |

## Board and marks

No frame but a 3-point ink rule. Coordinates sit in the corners of the outer squares on both devices.

| Moment | How it looks |
|---|---|
| Last move | Both squares tinted `hot` |
| Piece picked up | Its square solid `hot`, and it lifts with a hard offset |
| Square it can go to | A small solid ink square with a pale edge |
| Piece it can take | Four heavy corner brackets, like crop marks |
| Check | The king's square solid `hot`, a pale inner frame and a `+` |
| Promotion | A column of four pieces in an ink frame over the file, queen first |
| Mate or resignation | The beaten king lies on its side |
| Hint | A `hot` arrow over the pieces |
| Move being explained | An ink arrow under the pieces |
| Reason 1, 2 or 3 | An ink tab with a paper figure at the top left of the square |
| Keyboard cursor | A double frame, ink outside and paper inside |

## Pins

Pins are the chess marks themselves, on a small stamp at the top right of the square a piece moved to, and on the graph. An ordinary good move gets none. Good moves are square, doubtful and bad ones are diamonds, so shape, sign and colour all differ.

| Label | Stamp | Sign |
|---|---|---|
| Brilliant | Square, `hot` | `!!` |
| Strong | Square, ink | `!` |
| Best | Square, paper with an ink frame | A tick |
| Opening | Square, paper with an ink frame | An open book |
| Inaccuracy | Diamond, paper with an ink frame | `?!` |
| Mistake | Diamond, ink | `?` |
| Blunder | Diamond, `hot` | `??` |
| Missed win | Circle, paper with a `hot` frame | A crossed `#` |

## The advantage graph

A flat ink line over a tinted area, a rule across the middle, pins as stamps, and the score in an ink box.

## How screens are built

- **A band** belongs to a player: name, clock, what is happening and what they've taken. During a game, yours is the large one. Where there is no height for that, your words and clock share a row, and your clock is never the smaller of the two.
- **A screen** opens with its name in the voice, and divides what follows with rules.
- **One main action** is a solid `hot` bar, full width on the iPhone. Others are cells in a ruled row. A choice of a few is a row of cells with the chosen one solid ink.
- **Short and large:** a short screen sets its choices closer rather than cutting one in half. A list that goes on below ends at a heavy rule and doesn't show through under it. At the largest text sizes the main button stays in view: the picture of the board on Play and Puzzles is smaller, and left out on a very short screen; a puzzle's, a key moment's and a finished game's button is held at the bottom; a key moment is named before its graph; and a solved puzzle is scrolled to how it went. During a game the screen scrolls and the board keeps its size (D-052).
- **A review's board** is one width in all its parts. On a short iPhone it gives way, so that the move and why it matters can be read.
- **On the Mac, a screen with a board** puts its title at the head of the column beside it, so that the two line up.
- **Empty and failed states** speak chess too: `1.` for a list not yet started, `?` for something not yet known, `?!` for something that went wrong, with a sentence and a way out.
- **iPhone:** the four tabs stay the system's own tab bar. **Mac:** the system sidebar. Both are kept on purpose, for VoiceOver, large text and the platform's habits.

## Icon and launch

A vermilion field with a heavy ink `!!` whose two dots are squares. The launch colour is `paper`.

## Kept from the old design, on purpose

- The five places (Play, Puzzles, Games, Progress, and Settings) and how you move between them.
- Full-screen games, puzzles and reviews, and no close button in an iPhone game.
- The ruler that steps through moves, redrawn: it is the best way to look back with a thumb.
- The advantage graph shows winning chances (D-022).
- Every shortcut, menu command and gesture.
- The app's wording, except where a stamp now says it.
