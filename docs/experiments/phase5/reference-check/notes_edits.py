import sys
p, out = sys.argv[1:3]; s = open(p).read()
def sub(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:110]); s = s.replace(a, b)
sub("Ratings are converted with ChessGoals' table (Chess.com rapid 800, 1000, 1200, 1500, 1800 is about 1280, 1430, 1580, 1790, 2015 in Lichess rapid).", "Ratings are converted with ChessGoals' table: Chess.com rapid 800, 1000, 1200, 1500 and 1800 is about 1280, 1430, 1580, 1790 and 2015 in Lichess rapid, and about 1080, 1230, 1380, 1620 and 1880 in Lichess blitz. Maia-3 learned from blitz games, so it needs the second row.")
sub("| Praise labels and missed wins | The same 120 games; Brilliant on 1,529 games | Best 4 a game, Strong one in 4.6 games, Missed win one in 3, Brilliant one in 39 |", "| Labels in the app's order, with Missed win first | The same 120 games | 2.9 inaccuracies, 1.9 mistakes, 1.7 blunders, Missed win one in 3 games, Best about 4 a game |\n| Praise labels | The same 120 games; Brilliant on 1,529 games | Strong one in 4.6 games, Brilliant one in 39. A search of 3 million positions agrees with 45 of 52 and 67 of 78 of them. That leaves one in 5.3 and one in 46. |")
sub("A mate or material: 74% of blunders, 46% of mistakes, 39% of inaccuracies. A named pattern: 44, 16 and 12%.", "A mate or material: 74% of blunders, 46% of mistakes, 40% of inaccuracies. A mate or a named pattern: 43, 16 and 12%.")
i = s.index("### Simulated sync and device link"); k = s.index("| Database on the Mac, ordinary SQLite |")
s = s[:i] + """### Simulated sync and device link

These figures are from the final rules. The four reviewers had found faults in earlier ones, for example that deleted games never left iCloud, and that a withdrawn invitation could still start a game after a restart.

| Simulation | Size | Wrong at the end |
|---|---|---|
| Sync, two devices | 18,000 histories, 585,000 changes, 47,000 deletions, 14,700 second versions | 0 |
| Sync, three devices | 18,000 histories, 586,000 changes, 42,000 deletions, 19,700 second versions | 2: a game that had been brought back was deleted again |
| Device link | 200,000 games, 1,285,000 broken connections, 799,000 restarts | 1: a clock ran 26 seconds before the break was noticed |
| Which game is open | 9,000 evenings of invitations, games put off, breaks and restarts, 43,900 games | 0 |

To see whether the simulations notice mistakes, Claude broke the rules on purpose, one at a time:

| Broken sync rule | Wrong histories, of 1,500 with two devices | With three |
|---|---|---|
| The last save wins | 1,461 | 1,476 |
| Only Apple's list knows what's unsent | 1,116 | 1,072 |
| Removed variations leave no trace | 652 | 542 |
| A deletion always wins | 651 | 684 |
| Emptied games are refused by iCloud's version | 460 | 365 |
| Apple's sync state saved before the data | 295 | 386 |
| A takeback shortens the game | 241 | 218 |
| Keys that only one version has are dropped | 90 | 117 |
| Whichever review comes last stays | 78 | 85 |
| A day replaced as a whole | 69 | 34 |
| Records really deleted in iCloud | 58 | 65 |
| Stamps from the plain clock | 48 | 49 |
| An older app drops what it doesn't know | 47 | 52 |
| Thirty days counted from the stamp of the deletion | 25 | 12 |
| Hints only from the longer game | 12 | 5 |
| An older app reads what it can't understand | 11 | 18 |
| A received version replaces ours without merging | 5 | 11 |
| A change during sending is forgotten | 2 | 9 |
| Second versions get a random number | 0 | 24 |
| Second versions get a number from all their moves | 0 of 9,000 | 33 of 9,000 |
| An undone deletion keeps its old time | 8 of 9,000 | 6 of 9,000 |
| A held record stays after a readable one arrived | 0 of 9,000 | 2 of 9,000 |
| Emptied before the deletion was sent | 1 of 9,000 | 1 of 9,000 |

| Broken rule for the device link | Wrong games, of 5,000 |
|---|---|
| The Mac measures both clocks | 4,138 |
| No comparison after a break | 2,684 |
| Clocks run on while the devices are apart | 456 |
| A longer game on the iPhone is refused | 121 |
| The Mac answers before saving | 21 |
| The iPhone sends before saving | 20 |
| Draw offers carry no number | 20 |
| The time after the last move always counts | 18 |
| Moves carry no number | 17 |
| Draw offers survive a break | 9 |
| After equal games, the Mac's figure for the iPhone's clock counts | 8 |
| The Mac calls time for the iPhone | 3 |
| A resignation is dropped after a break | 1 |
| Messages from an old connection still count | 6 of 60,000 |
| The board stays open while apart | 1 of 60,000 |
| A missing event is ignored until the lengths are compared | 0 of 60,000, harmless |

| Broken rule for invitations | Wrong evenings, of 9,000 |
|---|---|
| The invitation isn't named again after a break | 3,188 |
| The open game isn't sent again | 2,089 |
| Withdrawn invitations aren't remembered | 726 |
| A game that was left can be reopened by an old answer | 473 |
| The open game is forgotten at a restart | 314 |
| A late acceptance counts | 180 |
| The iPhone creates games too | 67 |
| Withdrawn invitations are forgotten at a restart | 11 |
| Invitations survive a break | 0, harmless |

""" + s[k:]
sub("**Not settled:**\n", """### Pairing by code

- The app follows the scheme behind Bluetooth's comparison of six digits: one side commits to its random number before it sees the other's. That's what stops someone in between from trying numbers until the digits match. ([source](https://arxiv.org/abs/2006.16921); checked. The app's own version is untested.)
- Bluetooth's digits cover only one coordinate of each public key, which has been criticised. The app covers the whole key. (medium confidence for the criticism, read in search results only)

**Not settled:**
""")
sub("- Nothing has run in the real iCloud, on the iPhone or between two devices. GRDB hasn't been run either.", "- Nothing has run in the real iCloud, on the iPhone or between two devices. GRDB hasn't been run either. Sync and the device link were simulated separately, never at the same time.")
open(out, 'w').write(s); print(len(s), 'characters')
