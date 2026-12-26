# Chess app: feature scope

Status: approved on 2026-12-25 (D-019), and updated on 2026-12-26 with your decisions from Phases 4, 5 and 8. IDs such as D-010 and A-003 refer to the [decision log](chess-decision-log.md).

## Essential for version 1.0

Everything your brief marks as mandatory is here, on both Mac and iPhone.

### Computer opponents

- Choose a rating from beginner to advanced. It is shown as approximate ("about 1000") on Chess.com's scale. The exact range is set once strength has been measured.
- The label corrects itself from your results and your Chess.com rating, which you can enter in Settings (D-031). Without that rating, it stays at the first estimate.
- Choose a style: natural, aggressive, solid or tricky (D-014). Each style's effect on strength is measured against the natural version, and its label is adjusted.
- Choose an opening to practise against (D-014).
- A suggested opponent, based on the quiet strength estimate (D-009).
- Stockfish at full strength, for when you want the hardest game possible.
- A natural pace of up to about five seconds a move, or instant replies (A-008).
- Takebacks, hints, restart, resignation and draw offers (A-003). The computer plays on to the end unless you let it resign in Settings (D-036).

### Mac against iPhone

- Your two devices find each other and pair on their own (D-008).
- Play works without internet and without a shared Wi-Fi network.
- After a lock, a call or a lost connection, the game resumes where it stopped.
- Both devices apply the same rules and show the same position and clocks.

### Game review

- Opens on a summary: accuracy for both players, the evaluation graph, move counts by quality and the opening's name. From there you go to key moments or move by move (D-016).
- Key moments ask you to find a better move before showing the answer.
- Every move gets an evaluation and a label. "Brilliant" needs a strong move that players at your level rarely find.
- Reasons appear only when the app can verify them on the board. Otherwise it shows the better line (D-015).
- Shows how often players at your level find the best move.
- Missed chances, the best continuation and board highlights.
- Explore your own variations from any position.

### Puzzles

- Start at a rating you choose. It rises and falls with each puzzle's difficulty.
- Puzzles adapt to your level and come from the Lichess collection, which is free to redistribute.
- Sessions of ten, a daily puzzle, and missed puzzles that return later (A-005, A-006, A-007).
- Your own missed wins and saves become unrated puzzles (D-012).
- Rating history, results by theme, and the days you practised (D-011).

### Chess basics

- All the rules and draw conditions in your brief. A third repetition and fifty quiet moves end the game on their own (D-032).
- PGN and FEN import and export (D-017).
- A game library, move history and either board orientation. Deleted games wait thirty days in Recently Deleted (D-033).
- Clocks and time controls from bullet to classical, custom, or none (A-004).
- An analysis board where you can set up a position or play moves for both sides. A switch shows the engine's score and best lines (D-048).

### Real-board extras

- A two-sided chess clock on the iPhone (D-010). It pauses when you leave the app (D-047).
- Scan a board with the camera, then correct any misread squares (D-010). **This moves to a later version first if 1.0 takes too long (D-018).**

### Apple platform

- iCloud sync for games, unfinished games, reviews, puzzle progress and settings. The app works fully offline and without iCloud.
- Mac: menus, keyboard shortcuts, trackpad gestures and context menus.
- iPhone: one-handed play, both orientations and haptics.
- Light and Dark Mode, Dynamic Type, VoiceOver, reduced motion, and labels that don't rely on colour alone.

## Valuable additions, after 1.0

| Feature | Why it waits |
|---|---|
| Patterns across your games: recurring mistakes, results by opening | Needs a store of reviewed games first |
| Daily puzzle widget | Useful, but nothing depends on it |
| Finding saved games in Spotlight | The library has its own search |
| Handoff between devices | Sync already covers most of it |
| Puzzles by theme, and a list of all puzzles you've tried (A-044) | Sessions already mix themes at your level, and Progress shows results by theme |
| Two players on one device | You play on a real board or across devices |
| Chess.com import by username | You chose PGN files for 1.0 (D-017) |

## Future possibilities

- Playing friends on their own devices, and online play
- App Store or TestFlight release
- An iPad layout (A-002)
- More languages (D-013)
- Opening statistics and repertoire training. 1.0 has opening names only.
- Endgame tablebases, which give perfect play in simple endings
- Smoother explanation wording from Apple's on-device model

## Unnecessary

| Feature | Reason |
|---|---|
| Streak counters, badges and reminders | Work against calm (D-011) |
| Notifications | Nothing in a calm, offline app needs to interrupt you |
| Background analysis on the iPhone | A review runs when you open it. Measured in Phase 6, it takes about 20 seconds, so running it in the background would gain little (A-028). |
| Rating estimate from a single game | One published model is off by about 180 points on average (A-009) |
| Named opponent characters | You chose openings and styles instead (D-014) |
| Accounts, leaderboards and social features | Not needed for a personal app |
| Chess variants | Not in the brief |

## Where this differs from your brief

You approved these changes with the scope, except the fourth, which you decided later (D-034):

1. Streaks become a quiet practice history.
2. Notifications and background processing are left out. The brief asked to consider them.
3. Widgets and Spotlight come after 1.0. The brief asked for them where useful.
4. Positional mistakes show the better line without a reason, because no tested rule could prove them (D-034).
5. Endgames are analysed by Stockfish, without tablebases.
6. Multipeer Connectivity is replaced by Network framework, because Apple has deprecated it.

## Limits 1.0 will have

- Opponent ratings are estimates, based on public bots that run a larger version of the same model. They could be up to about 300 points off.
- About a quarter of blunders and more than half of mistakes will show a better line but no reason. The same goes for about four in ten brilliant and strong moves.
- Puzzle ratings use Lichess's puzzle scale, so they won't match your Chess.com puzzle rating.
- The connection between your Mac and iPhone works over your Wi-Fi. Without a Wi-Fi network it hasn't been tested yet.
