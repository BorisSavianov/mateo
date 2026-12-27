# Three directions

Shown on 27 December 2026. **Double bang was chosen** (D-065). Each runs from `prototypes/` until the clean-up in stage 5:

```
docs/design/redesign/prototypes/run.sh flag|lamp|bang mac [macgame|review] [light|dark]
docs/design/redesign/prototypes/run.sh flag|lamp|bang ios [game|play|moment] [light|dark]
```

The position is from the Opera Game, after 9...b5. The review words are written by hand: the app's own review calls 10.Nxb5 a strong move, not a brilliant one.

## Flag

**Idea.** Mateo is an enamelled chess clock, turned towards your seat.

- **Pieces and board.** Faceted, straight-edged pieces on a board of pale and enamel green.
- **Type.** DIN, the lettering of instruments, with the system face for sentences.
- **Colour and light.** A green case that carries your side of the screen. White dials by day, black dials lit amber by night.
- **Motion.** Pieces travel straight and stop dead. Your button on the case stands up when it's your turn. The hand lifts the flag in the last minutes and the flag falls at zero.
- **Sound and touch.** A dry switch click to set a piece down, a heavier one to capture, a single bell for check, the ticking of the mechanism at the end. One firm tap in the hand for each piece set down.
- **What you'd remember.** Watching your flag rise.

## Lamplight

**Idea.** One lamp hangs over the board and turns to whoever is moving.

- **Pieces and board.** Tall turned pieces that throw shadows, on a board of chalk and umber.
- **Type.** The system face, widely set.
- **Colour and light.** Noon by day, a dark room with one warm lamp by night. No accent colour: light is the accent, and red means check only.
- **Motion.** The light crosses the board when the turn passes and every shadow swings with it. It closes on a king in check.
- **Sound and touch.** Soft felted taps, a low breath as the lamp moves, one deep note for mate. Soft haptics.
- **What you'd remember.** The shadows turning to face you.

## Double bang

**Idea.** Chess already has a loud voice, `!! ? + #`, and Mateo speaks it very large.

- **Pieces and board.** Heavy flat silhouettes with a thick edge, on a board of paper and sage.
- **Type.** The system face, compressed and black.
- **Colour and light.** Paper, ink and one vermilion that means "to move" or "something happened". No light effects at all.
- **Motion.** When your turn arrives your half floods vermilion, then settles to paper with a red rule while you think. Check, a fine move and mate are stamped large.
- **Sound and touch.** Hard wooden knocks, a slap for a capture, a double stamp for `!!`, a ringside bell for mate. Two sharp taps for `!!`.
- **What you'd remember.** The giant `!!`, and `#` with "Mate."

## Critique

| | Strongest point | Main risk |
|---|---|---|
| Flag | A physical object with your side turned to you | Its drama is time. In a 10 minute game the flag hardly moves, and puzzles, review and analysis have no clock. Check, capture and mate have no treatment yet |
| Lamplight | The most atmosphere. Turn and check are told without words | It lives in the dark. In Light it is a quiet beige board, close to the expected look. Check dims the board just when you must answer. 32 moving shadows may threaten the 70 ms drag limit |
| Double bang | Identity and legibility at once, on every screen. Flat shapes look on the device as they were designed | Loud, and could tire. It can read as a sports or news app. Red serves both your turn and check |

What changed after the first pictures:

- Flag was a tidy grey app with two clocks in it. It was rebuilt round the enamel case.
- Lamplight was muddy by day, and its spotlight had a hard edge. Both were reworked.
- Double bang's red block stayed on screen all through your turn, against "while I am thinking, the screen is still". It is now a moment.

## Recommendation

**Double bang.** It answers both faults. The drama comes from chess's own marks, so it reaches puzzles, review and lists as well as the game. And there is nothing between the design and the device to lose: flat shapes and the system's type, which also leaves the most room under the speed limits.

If it should have more atmosphere, Lamplight's closing light can be borrowed for mate in Dark.

## Not yet checked

The prototypes are rough. Their pieces are drafts, the knight most of all. Nothing in them has been checked for the largest text sizes, Increase Contrast, VoiceOver or speed, nothing has run on a real device, and there is no sound. The Mac pictures are drawn by the prototype's own views straight to a file; the iPhone pictures are from an iPhone 16 simulator.
