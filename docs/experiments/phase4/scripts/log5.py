#!/usr/bin/env python3
# Bring the decision log, scope and design document up to date with Phase 4. Every old string must occur exactly once.
import sys
BASE = sys.argv[1]


def edit(name, pairs):
    p = f'{BASE}/{name}'
    s = open(p).read()
    for a, b in pairs:
        assert s.count(a) == 1, (name, s.count(a), a[:70])
        s = s.replace(a, b)
    open(p, 'w').write(s)
    print(name, len(s.splitlines()), 'lines')


DECISIONS = '''### D-025: The design details are accepted

- **Date:** 2026-12-25
- **Decision:** The finer details in the [design document](chess-design.md) stand (A-011), and the app's wording is US English (A-010).
- **Alternatives considered:** changing any of them first.
- **Rationale:** The design document said that starting Phase 4 accepts them. You started it and raised no objection.

### D-026: The app needs iOS 27 and macOS 27

- **Date:** 2026-12-25
- **Decision:** Older versions aren't supported.
- **Alternatives considered:** supporting older versions too.
- **Rationale:** Both your devices run 27.4, so there is one version to build and test for. You accepted Claude's recommendation.
- **What it commits us to:** anyone else who builds the app needs these versions too.

### D-027: Our code is under GPL v3 or later

- **Date:** 2026-12-25
- **Decision:** Everything written or drawn for the app carries the GPL, version 3 or later.
- **Alternatives considered:** AGPL v3 or later, the licence of Maia-3.
- **Rationale:** Stockfish and Lichess's app use the GPL, so code can move between the projects. The GPL and AGPL each allow combining with the other. You accepted Claude's recommendation.
- **What it commits us to:** Maia-3 keeps its AGPL licence and is listed separately. The script that converts it is published. Any code taken from Maia-3 stays under the AGPL.

### D-028: Our own rules for saving and sync

- **Date:** 2026-12-25
- **Decision:** Each device keeps its own database, using the GRDB library, and our own layer on Apple's CKSyncEngine syncs them. If both devices added different moves to the same game, both versions are kept.
- **Alternatives considered:** Apple's automatic sync (SwiftData), and our own rules without a library.
- **Rationale:** With Apple's automatic sync the last device to save wins, so moves can disappear without warning. You accepted Claude's recommendation.
- **What it commits us to:** more code to write and test. GRDB is the only outside library besides Stockfish.

### D-029: The scanning model downloads on your first scan

- **Date:** 2026-12-25
- **Decision:** The app offers the 23 MB download the first time you scan a board, after showing the model's noncommercial licence.
- **Alternatives considered:** including a fully free model, which misread about 15% of squares on a wooden set it hadn't seen. Leaving scanning out of 1.0.
- **Rationale:** It keeps a noncommercial model out of a GPL app and its public code. Lichess's GPL app also downloads a model of the same family, from its own server. The GPL's authors haven't ruled on this, so a little doubt remains. You accepted Claude's recommendation.
- **Still true:** scanning is the first thing to slip (D-018).

### D-030: The pieces are ready-made images

- **Date:** 2026-12-25
- **Decision:** The app shows the approved pictures in several sizes. It doesn't draw the pieces live in 3D.
- **Alternatives considered:** live 3D.
- **Rationale:** The board is always seen from the same angle, so both would look the same. Images are simpler and do no 3D work while you play. You accepted Claude's recommendation.
- **What it commits us to:** 1.0 can't tilt the board or move the light.

## Facts
'''

edit('chess-decision-log.md', [
    ('Last updated: 2026-12-25. Phase 1','Last updated: 2026-12-26. Phase 1'),
    ('and the details are in the [design document](chess-design.md). Sources are in the [research notes](chess-research-notes.md).',
     'and the details are in the [design document](chess-design.md). Phase 4 (Technical Architecture) is finished: the [architecture](chess-architecture.md) is written, and starting Phase 5 accepts it. Sources are in the [research notes](chess-research-notes.md).'),
    ('## Facts\n', DECISIONS),
    ('- You play on Chess.com and on a real board.\n',
     '- You play on Chess.com and on a real board.\n- You use a MacBook Air (M4, 16 GB) and an iPhone 16. Both run version 27.4 of their system.\n- An app you install from Xcode works for 365 days with your account. Installing it again renews it.\n'),
    ('| A-001 | Stockfish is the analysis engine. | Phase 4 |', '| A-001 | Stockfish is the analysis engine. | Tested in Phase 4, now part of A-012 |'),
    ('| A-010 | The app\'s wording is US English, as in "Philidor Defense". | Stated to you, open to objection |',
     '| A-010 | The app\'s wording is US English, as in "Philidor Defense". | Settled by D-025 |'),
    ('hints in two steps, and no close button during an iPhone game. | Starting Phase 4, unless you object |',
     '''hints in two steps, and no close button during an iPhone game. | Settled by D-025 |
| A-012 | The architecture's other choices stand: our own rules module, Stockfish 19 with one thread for each position, Maia-3 with 23 million parameters on Core ML, an opponent that doesn\'t stalemate you when it\'s far ahead, Glicko-1, 150,000 puzzles, the Mac in charge of two-device games, and the split into modules. | Starting Phase 5, unless you object |
| A-013 | Against the computer, the clocks stop when you leave the app. | Starting Phase 5, unless you object |
| A-014 | The iPhone Duo gets no design of its own in 1.0. When it's closed, the board shrinks so that everything fits. | Starting Phase 5, unless you object |
| A-015 | Signing out of iCloud leaves your games on the device. | Starting Phase 5, unless you object |
| A-016 | Opponents range from beginner level, below 800, to roughly 1900 on Chess.com's rapid scale, then Stockfish at full strength. The first labels are rough guesses, up to about 300 points off. | Starting Phase 5, unless you object |
| A-017 | Settings has an optional field for your Chess.com rating. Without it, opponent labels and your strength estimate can't be tied to real ratings. This changes the scope, which said that labels correct themselves from your results. | Starting Phase 5, unless you object |'''),
    ('| Q-004 | GPL v3 or AGPL v3 for our own code? Using Maia-3 would bring in AGPL v3. | Phase 4 |\n', ''),
    ('| Q-015 | How do Chess.com ratings convert to the Lichess blitz ratings Maia-3 expects, and what range can we offer? | Phase 4 |\n', ''),
    ('| Q-016 | Which Maia-3 size suits the iPhone: 5 or 23 million parameters? | Phase 6 |',
     '| Q-016 | Does the 23-million Maia-3 suit the iPhone too, or should it use the 5-million one? | Phase 6 |'),
    ('| Q-014 | How should the app fetch the noncommercial scanning model without breaching the GPL? | Phase 4 |\n', ''),
    ('| Q-018 | Are the pieces shown from ready-made images or drawn live in 3D? Claude leans toward images, which should use less battery. | Phase 4 |\n', ''),
    ('| Q-019 | Which iPhone do you have, and which iOS and macOS versions should the app support? This also decides whether the iPhone Duo gets its own layout. | Phase 4 |\n',
     '| Q-020 | How does our Maia-3 compare with the larger one the public bots use? Testing it needs a 316 MB download, which Claude will ask you about first. | Phase 6 |\n'),
    ('Closed: Q-001 and Q-003 (pricing) by D-002, Q-002 by D-003, Q-005 by D-004, Q-007 by D-005, Q-008 by D-006, Q-009 by D-007, Q-011 by D-011, Q-012 by D-010, Q-013 by D-017, and Q-006 (your rating) and Q-010 (where you play) under Facts.',
     'Closed: Q-001 and Q-003 (pricing) by D-002, Q-002 by D-003, Q-004 by D-027, Q-005 by D-004, Q-007 by D-005, Q-008 by D-006, Q-009 by D-007, Q-011 by D-011, Q-012 by D-010, Q-013 by D-017, Q-014 by D-029, Q-015 by the estimates behind A-016, Q-018 by D-030, Q-019 by D-026 and A-014, and Q-006 (your rating) and Q-010 (where you play) under Facts.'),
    ('- **Mitigations to weigh in Phase 4:** an App Store exception for our own code, asking the Stockfish team for its position, and offering the Mac app as a direct download too.',
     '- **Weighed in Phase 4:** we can add an App Store permission for our own code, but not for Stockfish or Maia-3. Decide on it before accepting code from anyone else, because every contributor would then have to agree. Asking the Stockfish team and offering the Mac app as a direct download wait until a release is planned.'),
    ('### R-003: Maia-3 on the iPhone is demonstrated by others, not by us\n\n- **Concern:** Open-source Swift projects already run Maia-3 on iPhones. [Emula](https://github.com/fianchettolab/emula) reports about 5 ms a move on an iPhone 17. Claude has not tested this, and nobody has published battery figures.\n- **Mitigation:** Confirm speed, battery use and correctness on your devices before building on it, once implementation is approved.',
     '### R-003: The engines are tested on your Mac, not on your iPhone\n\n- **Concern:** On your Mac, Maia-3 takes about a millisecond a move and Stockfish reviews a game in about 12 seconds. For the iPhone there are only other people\'s figures: [Emula](https://github.com/fianchettolab/emula) reports about 5 ms for a Maia-3 move on an iPhone 17. Nobody has published battery figures. We also store Maia-3 at half precision, which Emula rejected for missing its accuracy limit.\n- **Mitigation:** Measure speed, memory, heat, battery and accuracy on your iPhone before building on it. Full precision is the fallback.'),
    ('- **Concern:** No published measurement says how strongly Maia-3 plays at each setting. The older Maia bot trained on 1900-rated games holds a 1544 blitz rating on Lichess, and the one trained on 1100-rated games holds 1377.\n- **Mitigation:** Label ratings as approximate, convert between rating scales, and correct the labels from your results. Stockfish\'s limiter can\'t help below 1320.',
     '- **Concern:** Public Lichess bots give Maia-3\'s strength against people, but they run a larger version than ours, and their pages don\'t say how they choose moves. Converting their ratings to Chess.com is least certain up to about 1000, which is the lower half of your range. Labels could be off by up to about 300 points.\n- **Mitigation:** Play our version against the larger one before 1.0 (Q-020), say "about", and tie the labels to your Chess.com rating if you enter it (A-017).\n- **Correction:** this entry used to say that no measurement existed. The bots\' ratings turned up in Phase 4.'),
    ('- **Mitigation:** Prototype it early, and design every game to resume after a break.',
     '- **So far:** the encrypted connection works with both ends on your Mac.\n- **Mitigation:** Prototype it early, and design every game to resume after a break.'),
    ('R-002 (a close rival exists) was withdrawn, because D-001 means the app isn\'t competing.',
     '''### R-008: A failure inside Stockfish closes the whole app

- **Concern:** Stockfish shuts everything down if it can't get memory or a thread. A crash can't be contained either, because it runs inside the app. A missing network file no longer does this, because our own layer refuses it.
- **Mitigation:** Check the file before use, send it only possible positions, keep its memory small, and save every move first.

### R-009: Core ML may fall behind

- **Concern:** Apple now steers neural networks to its newer Core AI. Core ML still works and isn't deprecated.
- **Mitigation:** Maia-3 sits behind one small interface, so it can move to Core AI later.

### R-010: The iCloud layout can't be changed later

- **Concern:** Apple's permanent iCloud area lets an app add fields but never change or remove them.
- **Mitigation:** Phase 5 designs the layout as a whole. It's tried out in the development area before it becomes permanent.

### R-011: Sync is designed but untested

- **Concern:** None of it has run. It's also unknown whether iCloud announces changes to builds you start from Xcode when they use the permanent area.
- **Mitigation:** Build a small version of sync early, on both devices. The app also checks for changes whenever you open it.

R-002 (a close rival exists) was withdrawn, because D-001 means the app isn't competing.'''),
])

edit('chess-feature-scope.md', [
    ('- Opponent ratings are estimates. No published measurements exist for the model they rely on.',
     '- Opponent ratings are estimates, based on public bots that run a larger version of the same model. They could be up to about 300 points off.'),
    ('- The label corrects itself from your results.\n',
     '- The label corrects itself from your results. **To confirm:** Phase 4 found that this also needs your Chess.com rating, which you could enter in Settings (A-017).\n'),
])

edit('chess-design.md', [
    ('The finer details below are Claude\'s proposals (A-011). They stand unless you object, and starting Phase 4 accepts them.',
     'You accepted the finer details below by starting Phase 4 (D-025).'),
    ('and a full-width board would leave too little room for the trays and buttons. Its layout isn\'t drawn yet (Q-019).',
     'and a full-width board would leave too little room for the trays and buttons. There the board shrinks to fit (A-014). This isn\'t drawn yet.'),
])
