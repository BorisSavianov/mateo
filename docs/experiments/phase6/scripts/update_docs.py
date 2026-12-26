import re
D='docs/plans/'; F={}
def rep(f,a,b):
    s=F.setdefault(f,open(D+f).read()); assert s.count(a)==1,(f,s.count(a),a[:90]); F[f]=s.replace(a,b)
L='chess-decision-log.md'
rep(L,"Phase 5 (Data and Systems Design) is written: the [data design](chess-data-design.md) is ready for you to read, and its exact rules are in the [data reference](chess-data-reference.md).","Phase 5 (Data and Systems Design) is finished, and you accepted the [data design](chess-data-design.md) by starting Phase 6. Its exact rules are in the [data reference](chess-data-reference.md). Phase 6 (Performance Strategy) is written: the [performance strategy](chess-performance.md) is ready for you to read.")
rep(L,"## Facts\n","""### D-038: The data design's proposals are accepted

- **Date:** 2026-12-26
- **Decision:** A-018 to A-024 stand: the limits for labels, how the computer treats draws and styles, several unfinished games, missed puzzles, imports, the three kinds of record that sync, and the rules between your devices.
- **Alternatives considered:** changing any of them first.
- **Rationale:** The data design said that starting Phase 6 accepts them. You started it and raised no objection.
- **What it changes:** a move is a blunder from 20 points of lost winning chance, not from 15 as in the architecture (A-018).

### D-039: The iPhone reviews at full speed

- **Date:** 2026-12-26
- **Decision:** A review runs as fast as the iPhone allows. Measured on yours, a 40-move game takes about 20 seconds and about 0.25% of the battery. If the phone gets hot, the app switches to a slower saving mode by itself.
- **Alternatives considered:** always the saving mode, with about 65 seconds and 0.15%. The saving mode only below 20% battery or in Low Power Mode.
- **Rationale:** Much of the saving is lost because the screen stays on longer. You accepted Claude's recommendation.

### D-040: The screen stays on for five minutes while you think

- **Date:** 2026-12-26
- **Decision:** In a game against the computer, the iPhone's screen stays on while it's your turn. After five minutes without a touch, the phone may lock as usual. The game is saved and its clock stops.
- **Alternatives considered:** always on during a game. The phone's own setting, which can go dark while you're thinking.
- **Rationale:** A lit screen used about 5% of the battery an hour in the test, so it shouldn't stay on for a forgotten phone. You accepted Claude's recommendation.
- **What it leaves alone:** in games between your own devices, the screen stays on throughout, as the architecture says.

## Facts
""")
F[L]=F[L].replace("| Starting Phase 6 accepts it |","| Settled by D-038 |")
rep(L,"White's first move uses no time. | Settled by D-038 |\n","""White's first move uses no time. | Settled by D-038 |
| A-025 | Every performance goal has a target and a limit for your two devices, as listed in the performance strategy. A limit changes only if you agree. | Starting Phase 7 accepts it |
| A-026 | Reviews use four searches side by side and the same search size on both devices. On a hot iPhone they slow down, and on a very hot one they pause. | Starting Phase 7 accepts it |
| A-027 | The iPhone uses the same Maia-3 as the Mac, with 23 million parameters. The opponents' starting ratings stay as they are. | Starting Phase 7 accepts it |
| A-028 | When you leave the iPhone app, it saves, hands its changes to Apple's sync, gives back the engines' memory and stops. Reviews don't go on in the background. | Starting Phase 7 accepts it |
| A-029 | A fixed performance test runs on both devices at every milestone, and a milestone isn't finished while a limit is broken. Battery and heat are measured by hand before 1.0 and whenever an engine changes. | Starting Phase 7 accepts it |
""")
rep(L,"""| Q-016 | Does the 23-million Maia-3 suit the iPhone too, or should it use the 5-million one? | Phase 6 |
| Q-020 | How does our Maia-3 compare with the larger one the public bots use? Testing it needs a 316 MB download, which Claude will ask you about first. | Phase 6 |
""","")
rep(L,"Q-015 by the estimates behind A-016, Q-018 by D-030,","Q-015 by the estimates behind A-016, Q-016 and Q-020 by the measurements behind A-027, Q-018 by D-030,")
s=F[L]; a=s.index("### R-003"); b=s.index("### R-004"); F[L]=s[:a]+"""### R-003: The engines on your iPhone

- **Mostly settled in Phase 6.** Both engines ran on your iPhone 16. A review takes 20 seconds and Maia-3 answers in about 6 milliseconds, as accurately as on the Mac. Seven minutes of reviews without a break made the phone hot and about 40% slower, but nothing failed.
- **What remains:** the app keeps about 300 MB after the engines are closed. The remedy works on your Mac and hasn't run on the iPhone. The real screens will also need memory and power of their own.
- **Mitigation:** Try the remedy in the first milestone that contains Stockfish, and check the limits at every milestone (A-029).

"""+s[b:]
rep(L,"- **Concern:** Public Lichess bots give Maia-3's strength against people, but they run a larger version than ours, and their pages don't say how they choose moves.","- **Concern:** Public Lichess bots give Maia-3's strength against people, but their pages don't say how they choose moves.")
rep(L,"- **Mitigation:** Play our version against the larger one before 1.0 (Q-020), say \"about\", and tie the labels to your Chess.com rating if you enter it (A-017).","- **Ruled out in Phase 6:** the bots run a larger version than ours. In 4,500 games between the two, ours was level at 1000 and about 40 points weaker at 2200, so this hardly matters.\n- **Mitigation:** Say \"about\", and tie the labels to your Chess.com rating if you enter it (A-017).")
rep(L,"### R-006: The Mac-to-iPhone link is untested on your hardware","### R-006: The Mac-to-iPhone link is untested without Wi-Fi")
rep(L,"without a shared Wi-Fi network, but this pairing of Mac and iPhone hasn't been tried.","without a shared Wi-Fi network, but this hasn't been tried with your two.")
rep(L,"- **So far:** the encrypted connection works with both ends on your Mac.","- **So far:** over your Wi-Fi, your iPhone and Mac connected in 0.03 to 0.13 seconds, and a message usually took 6 milliseconds there and back. The encryption was only tested with both ends on your Mac.")
A='chess-architecture.md'
rep(A,"whose details are in the [data design](chess-data-design.md). Nothing here","whose details are in the [data design](chess-data-design.md), and of Phase 6, which are in the [performance strategy](chess-performance.md). Nothing here")
rep(A,"Nothing has run on your iPhone. Sources","Figures from your iPhone 16 are marked as such. Sources")
rep(A,"So the same test runs on your iPhone first. The fallback is full precision, at 92 MB.","On your iPhone's Neural Engine it agrees as closely as on the Mac: 397 of 400 first choices, and at most 0.72 points off. So full precision, at 92 MB, isn't needed.")
rep(A,"Emula reports three seconds on an iPhone 17 the first time after installing.","On your iPhone it took two seconds the first time after installing, then 0.03.")
rep(A,"1. **A match against the larger version** before 1.0, with both drawing moves by chance (Q-020). It needs the 316 MB download, which Claude will ask you about first.","1. **A match against the larger version**, with both drawing moves by chance. This was done in Phase 6: ours was level at 1000 and about 40 points weaker at 2200, so the ratings stay as they are.")
rep(A,"- **Size:** our model is smaller than the bots'. Against itself,","- **Size:** our model is smaller than the bots'. The match in Phase 6 showed that this hardly matters. Against itself,")
rep(A,"- Two searches at once use about 330 MB of memory, and four use 420 MB.","- Two searches at once use about 330 MB of memory, and four use 420 MB. A whole review takes about 500 MB on both devices.")
rep(A,"Closing an engine frees its memory for reuse, but the app's memory figure stays up. It didn't grow when Claude opened and closed four engines three times.","Closing an engine frees its memory for reuse, but the system still counts it as the app's. A small addition of ours, compiled in beside Stockfish's unchanged code, gives it back. On the Mac, 449 MB fell to 177.")
rep(A,"with four searches side by side. That's calculated from measured speeds. Phase 6 covers the iPhone.","with four searches side by side, and about 20 on your iPhone. Both are measured.")
rep(A,"which leaves room to save battery on the iPhone.","but the iPhone doesn't need a smaller search.")
rep(A,"| Speed, memory and battery | Phase 6 sets the targets and the method |","| Speed, memory and battery | The same test on both devices at every milestone, against the limits in the [performance strategy](chess-performance.md) |")
rep(A,"the database layout, and simulations of sync and of the device link\n","the database layout, and simulations of sync and of the device link\n- In Phase 6: whole reviews, memory, the database with GRDB, and a match against the public bots' larger Maia-3\n\n**On your iPhone, in Phase 6:** both engines, whole reviews, memory, heat, battery, a smooth board in SwiftUI, the database with GRDB, and a direct link to your Mac over Wi-Fi.\n")
rep(A,"""- Anything on the iPhone: engine speed, memory, heat, battery and Maia-3's accuracy
- A connection between two real devices
- iCloud sync, and GRDB itself
- Our Maia-3 against the public bots' larger version, and against people
- The board's smoothness in SwiftUI
""","""- A connection between your devices without Wi-Fi, and an encrypted one between the two
- iCloud sync
- Our Maia-3 against people
- The memory remedy on the iPhone
""")
rep(A,"- **Phase 6:** targets and measurements on both devices, how many searches run side by side, the iPhone's search size, the match against the larger Maia-3 (Q-020), and the final Maia-3 size for the iPhone (Q-016).\n","")
rep(A,"**Measured on your Mac only**, with both ends on the same computer:","**Measured between your two devices,** over your Wi-Fi and without encryption: connected in 0.03 to 0.13 seconds, and usually 6 milliseconds there and back. **Measured with encryption,** with both ends on your Mac:")
G='chess-data-design.md'
rep(G,"Everything else is Claude's proposal (A-018 to A-024). Starting Phase 6 accepts these proposals, and you can change any of them until then.","Everything else was Claude's proposal (A-018 to A-024), which you accepted by starting Phase 6 (D-038).")
s=F[G]; F[G]=re.sub(r"\n- \*\*Phase 6:\*\*[^\n]*","",s)
F[G]=F[G].replace("| Proposed, changes the architecture |","| Accepted, changes the architecture |").replace("| Proposed |","| Accepted |")
R='chess-data-reference.md'
rep(R,"and Phase 6 corrects them (Q-020).","and the match in Phase 6 showed that they need no correction.")
for f,s in F.items(): open(D+f,'w').write(s)
print('updated', list(F))
