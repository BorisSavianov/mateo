# The website: critique and redesign

30 December 2026. Judged from the source in `site/` served locally, at 1440 by 900 and 390 by 844, light and dark.

## What was wrong

### It was not there

`mateo-chess.vercel.app` answered 404 on every page, including the privacy and support pages that the app and the store link to. The Vercel project builds from the repository root, which has no `index.html`; a push to `main` replaced the earlier hand deploy of `site/`.

### Design and experience, worst first

| Problem | Effect |
|---|---|
| The first screen showed a starting position and no picture of the app. The first screenshot came about 2,000 pixels down. | Nobody could tell what Mateo looks like. A starting position is the least specific chess picture there is. |
| The line "says it out loud" sat on a silent page. The marks, which are the app's whole voice, appeared only after scrolling. | The one memorable idea was hidden. |
| About 9,600 pixels of scrolling, over a third of it rows such as "2. Nf3 d6" with nothing else. | Five things to say, spread across 33 half moves. Readers give up in the gaps. |
| The board only moved by scrolling. | No way to replay, step or jump, and keyboard users had nothing to operate. |
| Screenshots were 272 and 544 pixels wide. | The Mac review could not be read, so the strongest proof proved nothing. |
| On a phone the board filled the first screen. | Name, promise and download were all below the fold. |
| On a phone the board stayed over almost half the screen. | Text and pictures were cut off under it. |
| The download scrolled away with the header. | The main action was available at the start and the end only. |
| "iPhone: soon on the App Store" was a dashed button. | It looked like a broken or disabled control. |
| The footer sat inside the right-hand column. | The page looked unfinished at its end. |
| Narrow capitals and headings had almost no word space. | "Every slip" read as "Everyslip". |
| Help and privacy used the left half of a wide screen, with no contents list. | Long, flat and hard to scan. |
| A 658 KB font was preloaded, and there was no 404 page. | Slower first paint and a dead end for bad links. |

### What was right, and stays

The idea of one played game (D-073), Morphy's opera game, the app's paper, ink and vermilion, the condensed heavy type, square corners, the drawn pieces and the dedication.

## The new design

The brief is the app's own design (`redesign/design.md`): loud only at moments, one colour that means now, no light, no cards.

1. **Header that stays**, with the download in it.
2. **First screen:** the line set very large, ending in a vermilion `!!` that is stamped once. Under it the download and two real screens, a game on the Mac and a key moment on the iPhone.
3. **The game:** the board stays beside five short chapters, each on a move that earns it. No filler rows.

   | Move | Chapter | Picture |
   |---|---|---|
   | 3...Bg4?! | Play someone, not something | The game on iPhone |
   | 10.Nxb5! | Every turning point, with its reason | The review's own words, large |
   | 13.Rxd7! | Practice what you missed | A puzzle |
   | 16.Qb8+!! | Some moves get two marks | The dedication |
   | 17.Rd8# | Mate | |

4. **The ruler** under the board is the app's own way of stepping through moves: drag it, click it, or use the arrow keys.
5. **Also in Mateo:** the smaller features as ruled rows.
6. **"Your move.":** the download, flooding vermilion once and settling, as the app does when your turn comes.
7. **Help and privacy** get a contents column. A 404 page says `?!`.

On a phone the order is line, download, screen; the board is smaller and the ruler sits under it.

## Left out on purpose

- No analytics, cookies or outside requests. The privacy page says so and stays true.
- No new typeface and no new downloads.
- No claim about the iPhone version beyond "coming to the App Store".
