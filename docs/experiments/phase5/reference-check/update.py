# Brings the earlier documents in line with Phase 5. Every replacement must match exactly once, or nothing is written.
import sys, os
W = sys.argv[1]; F = {}
def doc(n): F[n] = open(os.path.join(W, n)).read(); return n
def sub(n, a, b):
    assert F[n].count(a) == 1, (n, F[n].count(a), a[:100]); F[n] = F[n].replace(a, b)
A = doc('chess-architecture.md')
sub(A, "Everything else was Claude's proposal (A-012 to A-017), which you accepted by starting Phase 5 (D-031). Nothing here authorizes code.", "Everything else was Claude's proposal (A-012 to A-017), which you accepted by starting Phase 5 (D-031). It was updated on 2026-12-26 with the results of Phase 5, whose details are in the [data design](chess-data-design.md). Nothing here authorizes code.")
sub(A, "| Draw offers to the computer | GameSession | Maia-3 also estimates its chances of winning, which decides its answer |", "| Draw offers to the computer | GameSession | Stockfish estimates the computer's chances, which decides its answer |")
sub(A, "Aggressive favours checks, captures and attacks on the king. Solid favours trades and a safe king.", "Aggressive favours checks and attacks on the king, and avoids trades. Solid favours trades and a safe king.")
sub(A, "4. When it's far ahead, it leaves out moves that stalemate you or repeat the position a third time.", "4. When it's far ahead, moves that stalemate you become four times less likely, and it never repeats a position for the third time.")
sub(A, "With the rule it won 75%. At 1200 the figure rose from 70% to 85%. People stalemate too, so Phase 5 decides whether a weak opponent may still slip now and then.", "People stalemate too, so a weaker opponent may still slip now and then, about as often as they do (D-037). With the rule as it stands, it wins 73% at 800 and 86% at 1200.")
sub(A, "4. **Labels.** Losing 5, 10 or 15 points of winning chance, out of 100, makes a move an inaccuracy, a mistake or a blunder. Brilliant and Strong also need Maia-3 to say the move is hard to find. Phase 5 sets the exact rules, including the one for a missed win.", "4. **Labels.** Losing 5, 10 or 20 points of winning chance, out of 100, makes a move an inaccuracy, a mistake or a blunder. Brilliant and Strong also need Maia-3 to say the move is hard to find. The [data design](chess-data-design.md#labels) has all the rules.")
sub(A, "mate, lost material, a double or discovered check, a fork, a pin, a skewer, an exposed king, a weak pawn. A detector has to return", "mate, lost material, a double or discovered check, a fork, a pin, a skewer and others. A detector has to return")
sub(A, "6. **Save.** The result is stored with the engine's version, the search size and the rating used. It syncs, so your other device doesn't repeat the work.", "6. **Save.** The scores and lines are stored inside the game, with the engine's version, the search size and the rating used. They sync, so your other device doesn't repeat the work.")
sub(A, "This compares Stockfish with itself, on games played by a computer. Real games at your level still have to be tested.", "This compares Stockfish with itself, on games played by a computer, with the last limit still at 15. With 20 the result is the same.")
sub(A, "**How many mistakes get a reason?** Nobody knows until the detectors exist. The tests count it on real games at your level. If it's too few, Claude brings D-015 back to you (R-005).", "**How many mistakes get a reason?** On 120 real games at your level, 74% of blunders, 46% of mistakes and 40% of inaccuracies. The others show only the better line (D-034).")
sub(A, "Its formula was fitted on players above 2300, so it may still be too sure at your level.", "Its formula was fitted on players above 2300, and at your level it's too sure: a side three pawns ahead scores 63 to 68%, not 75%. The app keeps the formula, because it only has to compare moves with each other. It never calls the figure your chance of winning.")
sub(A, "- **The daily puzzle** is picked from the date by a fixed rule, so both devices show the same one without internet.", "- **The daily puzzle** comes from a fixed list by the date, so both devices show the same one without internet.")
sub(A, "- **Missed puzzles** come back after a few days until you solve them, without changing your rating (A-006).", "- **Missed puzzles** come back after three days until you solve them, without changing your rating (A-006).")
sub(A, "- Every record says which version of the app wrote it. An older build leaves newer records alone and asks you to update.", "- Every record says which format it needs. An older build leaves records alone that it can't read, and asks you to update.")
sub(A, "Each device remembers the last version both of them had. If only one side has changed since then, its version counts, including a takeback. The table covers changes on both sides.", "Every version that arrives is merged with the device's own by fixed rules. They work without remembering what both devices last had in common, because a takeback is an event like any other: a longer version of the same game is always the later one. The [data design](chess-data-design.md#conflict-resolution) has the details.")
sub(A, "| Review | The most complete one from the newest engine |", "| Review, stored inside its game | The most complete one from the newest engine |")
sub(A, "It removes the game for good after 30 days.", "After 30 days in Recently Deleted (D-033), it removes the contents and keeps a tiny marker.")
sub(A, "the copy's number is worked out from the game and its moves, so both devices make the same copy.", "the copy's number is worked out from the game and its first different move, so both devices make the same copy.")
sub(A, "The permanent layout can be added to but not changed, so Phase 5 has to get it right.", "The permanent layout can be added to but not changed. So it holds a single general kind of record, and the app decides what goes inside.")
sub(A, "None of this has been tested. That includes whether iCloud announces changes to builds you start from Xcode when they use the permanent area.", "In 36,000 simulated histories, the rules lost nothing. Nothing has run in the real iCloud. It's also unknown whether iCloud announces changes to builds you start from Xcode when they use the permanent area.")
sub(A, "- **Lost connection:** each device sends a sign of life every couple of seconds. When it stops coming, the clocks stop. Once the devices meet again, they compare the whole game and carry on.", "- **Lost connection:** each device sends a sign of life every two seconds. After six seconds of silence, the clocks stop. Once the devices meet again, they compare the whole game and carry on. The [reference](chess-data-reference.md#11-messages-between-the-mac-and-the-iphone) lists every message.")
sub(A, "Two real devices, direct Wi-Fi and anything on the iPhone are still untested (R-006).", "The rules for broken connections held up in 200,000 simulated games. Two real devices, direct Wi-Fi and anything on the iPhone are still untested (R-006).")
sub(A, "- The review's search size, the puzzle lookup and the puzzle rating formula\n", "- The review's search size, the puzzle lookup and the puzzle rating formula\n- In Phase 5: labels and reasons on real games at your level, styles, answers to draw offers, the database layout, and simulations of sync and of the device link\n")
sub(A, "- The review on real games at your level\n", "")
sub(A, "- **Phase 5:** the exact database and iCloud layout, the messages between devices, the rules for each label and reason, the weights behind each style, when missed puzzles return, when the computer accepts a draw, and which draws are automatic.\n", "")
sub(A, "Each device commits to its key before the code appears, so a swapped key changes the code", "One device commits to a secret number first, so nobody in between can make both screens show the same code")
S = doc('chess-feature-scope.md')
sub(S, "Status: approved on 2026-12-25 (D-019).", "Status: approved on 2026-12-25 (D-019), and updated on 2026-12-26 with your decisions from Phases 4 and 5.")
sub(S, "- Takebacks, hints, restart, resignation and draw offers (A-003).", "- Takebacks, hints, restart, resignation and draw offers (A-003). The computer plays on to the end unless you let it resign in Settings (D-036).")
sub(S, "- All the rules and draw conditions in your brief.", "- All the rules and draw conditions in your brief. A third repetition and fifty quiet moves end the game on their own (D-032).")
sub(S, "- A game library, move history and either board orientation.", "- A game library, move history and either board orientation. Deleted games wait thirty days in Recently Deleted (D-033).")
sub(S, "4. Positional mistakes are explained only when a rule can verify them, such as an exposed king or a weak pawn.", "4. Positional mistakes show the better line without a reason, because no tested rule could prove them (D-034).")
sub(S, "- Some moves will show a better line but no reason.", "- About a quarter of blunders and more than half of mistakes will show a better line but no reason.")
D = doc('chess-design.md')
sub(D, "You accepted the finer details below by starting Phase 4 (D-025).", "You accepted the finer details below by starting Phase 4 (D-025). Phase 5 added a few things that [aren't drawn yet](#added-in-phase-5).")
sub(D, "An ordinary good move gets none. Phase 5 sets the exact rule for each label.", "An ordinary good move gets none. The [data design](chess-data-design.md#labels) has the rule for each label.")
sub(D, "| Play | Your unfinished game, a new game,", "| Play | Your unfinished games with the latest first, a new game,")
sub(D, "| Games | Every finished or imported game, with search. The + menu", "| Games | Every finished or imported game, with search, and Recently Deleted at the end. The + menu")
sub(D, "## Accessibility requirements\n", """## Added in Phase 5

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

## Accessibility requirements
""")
L = doc('chess-decision-log.md')
sub(L, "Phase 5 (Data and Systems Design) is under way. Sources are", "Phase 5 (Data and Systems Design) is written: the [data design](chess-data-design.md) is ready for you to read, and its exact rules are in the [data reference](chess-data-reference.md). Sources are")
sub(L, "Glicko-1, 150,000 puzzles, the Mac in charge of two-device games, and the split into modules. | Settled by D-031 |", "Glicko-1, 150,000 puzzles, the Mac in charge of two-device games, and the split into modules. | Settled by D-031, except for stalemates (D-037) |")
sub(L, "This changes the scope, which said that labels correct themselves from your results. | Settled by D-031 |\n", """This changes the scope, which said that labels correct themselves from your results. | Settled by D-031 |
| A-018 | Labels follow the rules in the data design. A move is a blunder from 20 points of lost winning chance, not 15, which matches Chess.com's published bands. **This changes the architecture you accepted.** | Starting Phase 6 accepts it |
| A-019 | The computer accepts a draw in an ending when its chances are about even or worse, and earlier only when it's clearly worse. It never offers one. If you let it resign, it waits for four hopeless turns in a row. Styles have a mild effect, and tricky is labelled 50 points higher. | Starting Phase 6 accepts it |
| A-020 | You can have several unfinished games. A takeback also puts the clocks back. A finished game never changes, and playing on from it starts a new game. Deleted games don't count toward your strength estimate. | Starting Phase 6 accepts it |
| A-021 | Missed puzzles come back after three days, until solved once. The daily puzzle comes from a fixed list rated 1000 to 1500 and counts for your puzzle rating. You choose your starting rating once, and it can't be started again. | Starting Phase 6 accepts it |
| A-022 | An import asks once which player is you and remembers the name. The same game isn't added twice. Importing a deleted game brings it back. | Starting Phase 6 accepts it |
| A-023 | Three kinds of record sync: games with their reviews, days of practice, and settings. They're merged by the rules in the data design. With another iCloud account, the app asks whether to add your games to it, or turns iCloud off. | Starting Phase 6 accepts it |
| A-024 | Between your devices, the whole game is compared after every new connection before the board opens. After a lost connection it opens again by itself. After "Finish later" it waits until one of you invites the other to go on. White's first move uses no time. | Starting Phase 6 accepts it |
""")
sub(L, "### R-005: Many moves may get no written reason\n\n- **Concern:** D-015 favours trust over coverage. If too few mistakes can be explained, reviews would fall short of your brief.\n- **Mitigation:** Measure how many mistakes get a reason on real games in your rating range, and return to D-015 if it's too few.", "### R-005: Many moves get no written reason\n\n- **Concern:** D-015 favours trust over coverage. If too few mistakes can be explained, reviews would fall short of your brief.\n- **Measured in Phase 5:** on 120 real games at your level, 74% of blunders, 46% of mistakes and 40% of inaccuracies get a reason. You kept D-015 knowing the first two figures (D-034). This is now a known limit of 1.0.")
sub(L, "- **So far:** the encrypted connection works with both ends on your Mac.", "- **So far:** the encrypted connection works with both ends on your Mac. The rules for broken connections held up in 200,000 simulated games.")
sub(L, "- **Mitigation:** Phase 5 designs the layout as a whole. It's tried out in the development area before it becomes permanent.", "- **Mitigation:** The layout is a single general kind of record with one encrypted field, and the app decides what goes inside. So it should never have to change. It's still tried out in the development area before it becomes permanent.")
sub(L, "### R-011: Sync is designed but untested\n\n- **Concern:** None of it has run. It's also unknown", "### R-011: Sync has only been simulated\n\n- **Concern:** In 36,000 simulated histories the rules lost nothing, but they haven't run in the real iCloud. It's also unknown")
for n, s in F.items(): open(os.path.join(W, n), 'w').write(s)
print('updated', list(F))
