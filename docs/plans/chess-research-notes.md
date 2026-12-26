# Chess app: research notes

Gathered on 2026-12-25 from public sources: four research agents in Phase 2, and four more in Phase 4 together with Claude's own measurements ([last section](#phase-4-architecture)). Three reviewers then checked the architecture, and their corrections are included. On 2026-12-26, three more research agents, four reviewers and Claude's own measurements followed for [Phase 5](#phase-5-data-and-systems-design), and the same again for [Phase 6](#phase-6-performance). "Checked" means Claude also confirmed the main figure or wording at the source. Everything else is as the agent reported it, with the agent's own confidence.

## Computer opponents

- Maia-3 trains on Lichess blitz games only, January 2023 to July 2025, resampled into 22 bins: below 600, 100-point bins from 600 to 2600, and above 2600. Rapid is not used. ([source](https://arxiv.org/pdf/2605.19091); high confidence; as of ICLR 2026)
- Maia-3 takes both players' ratings as inputs (SelfElo, OppoElo), interpolated between embeddings for 0 and 5000; code clamps to that range. So 0-5000 is accepted, but data support below 600 is one pooled bin. ([source](https://raw.githubusercontent.com/CSSLab/maia3/main/maia3/models.py); high confidence; as of main, 2026-05)
- Input is the current plus 7 past positions (history 8). The UCI engine by default repeats the current position unless --use-uci-history is set. Clock input is off by default. Outputs: 4352-way move logits, loss/draw/win value, and a 'ponder' scalar. ([source](https://raw.githubusercontent.com/CSSLab/maia3/main/maia3/uci.py); high confidence; as of main, 2026-05)
- Move-match accuracy: 55.4% (5M), 56.6% (23M), 57.1% (79M). By rating, read from paper Figures 5-6: about 48% at 600, 49% at 800, about 51% at 1000, 54.5% for 1200 vs 1200. History helps low ratings most (54.0% without, 55.4% with). ([source](https://arxiv.org/pdf/2605.19091); medium confidence; as of ICLR 2026)
- Allie, online human blitz games: against 1100-rated players, temperature-1 sampling (Allie-Policy) performed at 1134, greedy at 1799, Maia (nearest model) at 1251. Adaptive search averaged 49 Elo calibration error versus 127 for policy sampling. ([source](https://arxiv.org/pdf/2410.03893); checked; as of arXiv 2410.03893)
- Maia-3 code and weights are AGPL-3.0; Maia-2 code and weights (rapid_model.pt, blitz_model.pt) are MIT; original Maia is GPL-3.0. Maia-3's Hugging Face card says CC BY 4.0 applies to the paper only and defers to the repo. ([source](https://raw.githubusercontent.com/CSSLab/maia2/main/README.md); checked; as of 2026-12-25)
- AbdullahSWE/Maia3-CoreML (unofficial, AGPL-3.0, coremltools 9.0) ships fp16 packages: 5M about 10 MB, 23M about 46 MB. Legal top-1 agreement with PyTorch was 127/128 for both. Original checkpoints are 21.0 MB and 91.8 MB. ([source](https://github.com/AbdullahSWE/Maia3-CoreML); medium confidence; as of pushed 2026-12-06)
- fianchettolab/emula (AGPL-3.0) runs Maia-3 on Core ML in Swift and reports 23M at about 92 MB fp32 and about 5 ms per move on an iPhone 17. It keeps fp16 only if it passes a parity check. ([source](https://github.com/fianchettolab/emula); checked; as of pushed 2026-11-14)
- Trickfest/MaiaEmbedded (Swift, iOS and macOS, AGPL-3.0) runs Maia-3 79M via ONNX Runtime CPU: warm median 16.1 ms on iPhone 16 Pro Max, peak footprint 754.8 MiB, model 316 MB. Its benchmarks do not measure battery. ([source](https://github.com/Trickfest/MaiaEmbedded/blob/main/Docs/Benchmarks.md); high confidence; as of 2026-10-26)
- Latest Stockfish is 19, released 2026-09-05. UCI_Elo ranges 1320-3190, calibrated at 120s+1s and anchored to CCRL 40/4 (engine ratings, not human Chess.com ratings). UCI_LimitStrength overrides Skill Level. ([source](https://official-stockfish.github.io/docs/stockfish-wiki/UCI-Protocol-and-Stockfish-Commands.html); checked; as of Stockfish 19 docs)
- Skill Level enables MultiPV and picks at depth 1+level, adding a deterministic plus random bonus to weaker moves (weakness = 120 - 2*level). UCI_Elo maps to a fractional level by a cubic fitted against the Stash engine. ([source](https://raw.githubusercontent.com/official-stockfish/Stockfish/master/src/search.cpp); high confidence; as of master, 2026-12-25)
- Stockfish 19's default network nn-1a298aa575a0.nnue is 98,511,183 bytes; the macOS universal archive is 82,323,876 bytes. ([source](https://tests.stockfishchess.org/api/nn/nn-1a298aa575a0.nnue); high confidence; as of sf_19)
- The Maia paper found depth-limited Stockfish's human move matching rises monotonically with player rating, so weakened Stockfish does not target a particular skill level; Maia models instead peak near their training rating. ([source](https://arxiv.org/pdf/2006.01855); high confidence; as of KDD 2020)
- Lichess ratings on 2026-12-25 (blitz / rapid): maia1 (1100 model) 1377 / 1490; maia5 (1500) 1411 / 1709; maia9 (1900) 1544 / 1715. Rating deviation 45; hundreds of thousands of games. A 800-point label spread gave under 250 points. ([source](https://lichess.org/api/user/maia1); checked; as of 2026-12-25)
- The original Maia authors state the models play stronger than their training rating because they make the average move; the bots run one node (no search) and use opening books. ([source](https://raw.githubusercontent.com/CSSLab/maia-chess/master/README.md); high confidence; as of master)
- ChessGoals (July 2026; players with RD under 150): Chess.com blitz 500/1000/1500 maps to Chess.com rapid 815/1255/1655 (N=10,156) and to Lichess blitz 1090/1425/1755 (N=1,935), Lichess rapid 1290/1615/1905 (N=1,066). ([source](https://chessgoals.com/rating-comparison/); medium confidence; as of July 2026)
- Derived by me from ChessGoals' page polynomials: Chess.com rapid 800/1000/1200/1500/1800 is roughly Lichess blitz 1080/1230/1380/1620/1880 and Lichess rapid 1280/1430/1580/1790/2015. This chains through Chess.com blitz, so error compounds. ([source](https://chessgoals.com/rating-comparison/); low confidence; as of July 2026)
- Allie (CMU) models human think time (Pearson r = 0.697 with real times) and uses it to set adaptive search budget, reaching 49 Elo mean skill gap from 1100 to 2500. Its repository ippolito-cmu/allie is MIT. ([source](https://arxiv.org/pdf/2410.03893); high confidence; as of arXiv 2410.03893)

**Not settled:**

- Q2: no measurement of Maia-3's actual playing strength at a set rating, and none of how temperature or top-p change it. Searched the paper text by keyword, the README, and the web; the paper's Elo results concern the Leela-CF engine models, not Maia-3.
- Q2: no table of exact per-band accuracy below 1200; values are read from figures.
- Q4: no battery or energy measurement, and no confirmation that any port runs on the Neural Engine. Operations that might be hard (nn.MultiheadAttention with a per-head float bias mask, einsum, per-position bias generation) have already been converted by the community ports; I did not verify their parity myself.
- Q4: no official CSSLab Core ML or ONNX release seen; no MLX port of Maia-3 found. Leela-network ports and Maia-2 Core ML were not surveyed (IndieFoundry/maia2-onnx exists, MIT per GitHub, not opened).
- Q1: whether the released ponder (think-time) head is trained and useful.
- Q8: Allie model-weight licence not checked.

## Mac-to-iPhone play

- Multipeer Connectivity is deprecated: MCSession carries deprecatedAt 27.0 on iOS, iPadOS and macOS 10.10+ with 'Use Network Framework instead'. TN3213 says Xcode 27 deprecates the whole framework. ([source](https://developer.apple.com/documentation/multipeerconnectivity/mcsession); checked; as of 2026-12-25)
- An Apple DTS engineer lists Multipeer Connectivity drawbacks: good latency but poor throughput, no flow control, bugs, and peer-to-peer Wi-Fi always enabled. ([source](https://developer.apple.com/forums/thread/776069); high confidence; as of first posted 2025-03-07, updated 2026-07-14)
- NetworkConnection, NetworkListener and NetworkBrowser require iOS 26.0 and macOS 26.0. includePeerToPeer dates from iOS 12 and macOS 10.14. The new API opts in with peerToPeerIncluded(true). ([source](https://developer.apple.com/documentation/technotes/tn3213-moving-from-multipeer-connectivity-to-network-framework); high confidence; as of 2026-07-14)
- Apple peer-to-peer Wi-Fi works without a configured Wi-Fi network, is supported directly by Network framework through opt-in, and only works between Apple devices. ([source](https://developer.apple.com/documentation/technotes/tn3151-choosing-the-right-networking-api); high confidence; as of 2026-07-23)
- Apple warns peer-to-peer Wi-Fi can reduce network performance; stop browsing as soon as a peer is chosen. It suggests considering Wi-Fi Aware instead, which is unavailable to native macOS. ([source](https://developer.apple.com/documentation/technotes/tn3213-moving-from-multipeer-connectivity-to-network-framework); high confidence; as of 2026-07-14)
- Platform lists: Wi-Fi Aware is iOS, iPadOS, Mac Catalyst 26.0 (supported devices listed are only iPhone 12+ and iPads). DeviceDiscoveryUI is iOS/iPadOS/Catalyst 26.0 and tvOS 16. AccessorySetupKit is iOS/iPadOS 18.0. None lists native macOS. ([source](https://developer.apple.com/documentation/wifiaware); high confidence; as of 2026-12-25)
- Group Activities (macOS 12+, iOS 15+) runs over FaceTime infrastructure. Apple's nearby-sharing documentation describes only Vision Pro wearers, from visionOS 26, not Mac-to-iPhone. ([source](https://developer.apple.com/documentation/groupactivities/configure-your-app-for-sharing-with-people-nearby); medium confidence; as of 2026-12-25)
- An archived Apple guide says GameKit's standard UI can find nearby players over Wi-Fi or Bluetooth without a current Game Center server connection. Current docs still require authenticating the local player; fully offline authentication is unconfirmed. ([source](https://developer.apple.com/library/archive/documentation/NetworkingInternet/Conceptual/GameKit_Guide/Matchmaking/Matchmaking.html); low confidence; as of 2016-06-13)
- Local network privacy applies from iOS 14 and macOS 15. The first local operation shows an alert; the choice is changed in Settings (System Settings on macOS) under Privacy & Security > Local Network. Apps need NSLocalNetworkUsageDescription and, for Bonjour, NSBonjourServices. ([source](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy); high confidence; as of 2026-10-06)
- If refused, Bonjour operations wait with kDNSServiceErr_PolicyDenied (-65570) and TCP connections wait with unsatisfiedReason localNetworkDenied, retrying automatically if later allowed. The first operation may fail while the alert is still open. Peer-to-peer Bonjour can trigger the alert off Wi-Fi. ([source](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy); high confidence; as of 2026-10-06)
- TN2277 advises closing listening sockets and Bonjour registrations on backgrounding and reopening on foreground; suspended apps may have socket resources reclaimed. If reopening a data connection is cheap, close and reopen it too. ([source](https://developer.apple.com/library/archive/technotes/tn2277/_index.html); medium confidence; as of 2011-03-30 (archived))
- TN3213: QUIC idle timeout defaults to 30 seconds on Apple platforms, QUIC keepalives and TCP keepalives are off by default, and TCP send timeout is infinite by default. ([source](https://developer.apple.com/documentation/technotes/tn3213-moving-from-multipeer-connectivity-to-network-framework); high confidence; as of 2026-07-14)
- Network framework TLS-PSK does not work with QUIC or TLS 1.3 and only works with the older NWConnection API. The new API path is TLS or QUIC with a SecIdentity and custom certificate validation; Apple platforms have no API to create identities. ([source](https://developer.apple.com/documentation/technotes/tn3213-moving-from-multipeer-connectivity-to-network-framework); checked; as of 2026-07-14)
- Apple's TicTacToe sample derives a TLS pre-shared key from a random 4-digit passcode (TLS_PSK_WITH_AES_128_GCM_SHA256), sets includePeerToPeer and TCP keepalive (idle 2 s). Its targets are iOS, tvOS and watchOS, not native macOS. ([source](https://developer.apple.com/documentation/network/building-a-custom-peer-to-peer-protocol); high confidence; as of Xcode 27 sample)
- Keychain items with kSecAttrSynchronizable set to true sync through iCloud to the user's other devices, including passwords, certificates and keys since iOS 14 and macOS 11. Sharing between apps depends on access groups. ([source](https://developer.apple.com/documentation/security/ksecattrsynchronizable); high confidence; as of 2026-12-25)
- Lichess's chess library keeps clocks authoritative on the server: move time is elapsed time minus lag compensation, capped by a per-player quota that replenishes each move. ([source](https://github.com/lichess-org/scalachess/blob/master/core/src/main/scala/LagTracker.scala); high confidence; as of master, 2026-12-25)

**Not settled:**

- Q2: no Apple statement tested specifically for the new NetworkListener/NetworkBrowser API between a Mac and an iPhone with no shared network; support is inferred from TN3213 and TN3151. Needs a hardware test, including whether Wi-Fi must be switched on.
- Q6: no current Apple documentation for the new API on screen lock or suspension. Developer forum threads 840808 and 802375 returned a bot check or HTTP 429 and were not read; search snippets of DTS replies agree with TN2277.
- Q4: Core Bluetooth exists on both platforms and needs no internet by design (inference); no chess-relevant Apple guidance found. GameKit fully offline authentication unconfirmed.
- Q7: no Apple sample that distributes a peer secret through iCloud Keychain; none for two-owner pairing beyond the passcode sample.
- Q8: no authoritative source comparing host authority with mirrored append-only move lists, or clock fairness between two local devices.

## Game review

- Lichess Win% = 50+50*(2/(1+exp(-0.00368208*cp))-1), with cp clamped to ±1000; a mate score is treated as ±1000 cp. File: scalachess core/src/main/scala/eval.scala. ([source](https://raw.githubusercontent.com/lichess-org/scalachess/master/core/src/main/scala/eval.scala); high confidence; as of master, 2026-12-25)
- Move accuracy = 103.1668100711649*exp(-0.04354415386753951*winDiff) - 3.166924740191411 + 1, clamped 0-100; 100 if Win% did not drop. File: lila modules/analyse/src/main/AccuracyPercent.scala. ([source](https://raw.githubusercontent.com/lichess-org/lila/master/modules/analyse/src/main/AccuracyPercent.scala); high confidence; as of master, 2026-12-25)
- Game accuracy per colour is the average of a volatility-weighted mean and a harmonic mean of move accuracies. Window size is (positions-1)/10 clamped to 2-8; weight is the window's Win% standard deviation clamped to 0.5-12. ([source](https://raw.githubusercontent.com/lichess-org/lila/master/modules/analyse/src/main/AccuracyPercent.scala); high confidence; as of master, 2026-12-25)
- Lichess judges Inaccuracy, Mistake, Blunder at winning-chance drops of 0.1, 0.2, 0.3 on a -1..+1 scale (5, 10, 15 Win% points). Separate rules cover created or lost forced mates. File: lila modules/tree/src/main/Advice.scala. ([source](https://raw.githubusercontent.com/lichess-org/lila/master/modules/tree/src/main/Advice.scala); checked; as of master, 2026-12-25)
- Chess.com expected-points loss bands: Best 0.00; Excellent 0.00-0.02; Good 0.02-0.05; Inaccuracy 0.05-0.10; Mistake 0.10-0.20; Blunder 0.20-1.00. Expected points depend on engine evaluation and player rating; the formula was not seen. ([source](https://support.chess.com/en/articles/8572705-how-are-moves-classified-what-is-a-blunder-or-brilliant-and-etc); high confidence; as of undated ('Updated over a week ago'), fetched 2026-12-25)
- Chess.com Great: a move critical to the outcome (e.g. losing to equal, equal to winning, only good move). Brilliant: a good piece sacrifice, best or nearly best, not leaving you bad, not already completely winning without it. Both are more lenient for newer players. ([source](https://support.chess.com/en/articles/8572705-how-are-moves-classified-what-is-a-blunder-or-brilliant-and-etc); high confidence; as of undated, fetched 2026-12-25)
- Chess.com's Game Rating compares move quality with what is expected at the player's rating; it warns single games can differ greatly from true strength, especially with large rating gaps or in bot games. No formula or error figure is given. ([source](https://support.chess.com/en/articles/10773754-how-is-game-rating-calculated-in-game-review); high confidence; as of undated, fetched 2026-12-25)
- RatingNet (CNN-LSTM over positions and clock times, trained on over one million Lichess games) reports a mean absolute error of about 182-183 rating points on its test set. ([source](https://arxiv.org/html/2409.11506v2); checked; as of arXiv v2)
- lichess-puzzler tagger/cook.py (AGPL-3.0) uses hand-written python-chess rules over a puzzle's solution line: fork, pin, skewer, discovered attack, hanging piece, trapped piece, deflection, attraction, interference, intermezzo, sacrifice, x-ray, clearance, capturing defender, named mates, endgame types and more. ([source](https://raw.githubusercontent.com/ornicar/lichess-puzzler/master/tagger/cook.py); high confidence; as of repo pushed 2026-10-23)
- Maia's web platform (GPL-3.0) generates position descriptions in words from fixed phrase banks plus Stockfish and Maia numbers, including findability and tempting-wrong-move wording. File: src/hooks/useAnalysisController/useDescriptionGenerator.ts. ([source](https://raw.githubusercontent.com/CSSLab/maia-platform-frontend/main/src/hooks/useAnalysisController/useDescriptionGenerator.ts); high confidence; as of main, 2026-12-25)
- TRACE-Chess (2611.36459) grounds an LLM in a pruned engine search tree. On 100 puzzles, deterministic claim precision was 0.903 recursive, 0.887 single-call, 0.853 position-only. Recursive explanations still had 8-12% incidence per error type in human evaluation. ([source](https://arxiv.org/html/2611.36459); high confidence; as of 2026-11-26)
- ACT-Eval (2608.04240) splits commentary into atomic claims checked with engine and board tools. GPT-5.4 without tools produced 22.0% incorrect sub-claims; smaller open-weight models exceeded 40%. Tools improved accuracy, but coverage of strategic ideas stayed limited. ([source](https://arxiv.org/abs/2608.04240); checked; as of v2, 2026-12-01)
- 2610.23166 (now titled 'Explaining Chess and Go with Discovered Motifs') tests motifs as Python predicates on unseen positions. Mean generalization score was 0.079 for direct prompting and 0.235 with BinProp; chess masters preferred BinProp 59.9% of the time. ([source](https://arxiv.org/html/2610.23166); high confidence; as of 2026-10-16, revised by 2026-11-25)
- Apple's on-device model has a 4,096-token context window per session. It has three versions (26.0-26.3, 26.4, 27.0). Guided generation uses constrained sampling, which guarantees output format, not factual truth (the last clause is inference). ([source](https://developer.apple.com/tutorials/data/documentation/technotes/tn3193-managing-the-on-device-foundation-model-s-context-window.md); high confidence; as of fetched 2026-12-25)
- Apple lists tasks to avoid with the on-device model: basic math, code creation and logical reasoning. It requires an Apple Intelligence device in a supported region, with Apple Intelligence turned on and the model downloaded. ([source](https://developer.apple.com/tutorials/data/documentation/foundationmodels/generating-content-and-performing-tasks-with-foundation-models.md); checked; as of fetched 2026-12-25)
- Apple Intelligence on iOS/macOS 27 needs iPhone 15 Pro/Pro Max, iPhone 16 or later, or an M1-or-later Mac. Languages: English, Danish, Dutch, French, German, Italian, Norwegian, Portuguese, Spanish, Swedish, Turkish, Vietnamese, Chinese (two), Japanese, Korean. ([source](https://support.apple.com/en-us/121115); high confidence; as of 2026-12-14)
- Lichess server requests nodes per position by origin: 1,000,000 for user-requested game/study analysis, 5,000,000 official broadcasts, 300,000 and 100,000 for automatic jobs; sent to clients under the sf18 key. Files: lila modules/fishnet Work.scala, JsonApi.scala. ([source](https://raw.githubusercontent.com/lichess-org/lila/master/modules/fishnet/src/main/Work.scala); high confidence; as of master, 2026-12-25)
- Maia-2 reports top-1 human move matching of 53.25% average (51.72% for players at or below 1599). On about 100K positions, the correct move's probability rose monotonically with skill in about 27% (about 1% for Maia-1). Training data: Lichess rapid. ([source](https://arxiv.org/html/2409.20553v2); medium confidence; as of arXiv v2)

**Not settled:**

- Q1: lichess.org/page/accuracy returned 403 (WebFetch and curl); constants come from source code instead.
- Q2: Chess.com's expected-points curve by rating, and numeric criteria for Great/Brilliant, were not on the article opened.
- Q3: Tijhuis et al. 2023 (IEEE CoG, single-game rating prediction) results not read; Tilburg page is behind a bot check.
- Q6: no published measurement of Apple's model's faithfulness when only rephrasing supplied facts (one web search).
- Q7: no citable Stockfish 17/18 nodes per second for recent iPhones or M4/M5 Macs. Only a forum post: M4 Pro 28,528,719 nps with Stockfish 14.1, threads unstated (talkchess.com/viewtopic.php?p=974980, Jan 2025). Measure with 'bench' on the target devices.
- Q8: maiachess.com blog (429/bot check) and the Lichess announcement (403) not opened. Presentation seen only in source: components MovesByRating, MoveMap, and BlunderMeter ('Best Moves', 'OK Moves', 'Blunders').

## Data, libraries and assets

- Lichess puzzle database has 6,217,718 rated, tagged puzzles. Compressed file lichess_db_puzzle.csv.zst is 311,006,374 bytes (HEAD content-length), about 311 MB. Page says last updated 2026-12-24. ([source](https://database.lichess.org/); checked; as of 2026-12-24 (page); CDN last-modified header 2026-12-01)
- Puzzle CSV columns are PuzzleId, FEN, Moves, Rating, RatingDeviation, Popularity, NbPlays, Themes, GameUrl, OpeningTags, DailyDate. Moves are UCI, FEN is the position before the opponent's move, Popularity runs from -100 to 100, and Rating is Glicko-2 based. ([source](https://database.lichess.org/); high confidence; as of 2026-12-24)
- Lichess puzzle and database exports are released under CC0: usable for research, commercial purposes and redistribution without permission. ([source](https://database.lichess.org/); high confidence; as of 2026-12-24)
- Theme list is lila translation/source/puzzleTheme.xml: 150 string entries, 73 with a Description suffix and 77 without. The 77 are presumed themes but not verified one by one, and the count may include non-theme strings. ([source](https://raw.githubusercontent.com/lichess-org/lila/master/translation/source/puzzleTheme.xml); medium confidence; as of lila master at fetch time (2026-12-25))
- lichess-org/chess-openings has five TSV files a.tsv to e.tsv with columns eco, name, pgn, totalling 3,865 data rows (header lines excluded). Dist files add uci and epd. Also published as Apache Parquet on Hugging Face. ([source](https://raw.githubusercontent.com/lichess-org/chess-openings/master/a.tsv); high confidence; as of repo pushed 2026-11-20)
- chess-openings licence is CC0 1.0 according to the GitHub licence metadata (spdx cc0-1.0). The LICENSE file path returned 404, so the licence rests on API metadata, not the file text. ([source](https://api.github.com/repos/lichess-org/chess-openings); medium confidence; as of 2026-12-25)
- Chess.com Published Data API: list monthly archives at https://api.chess.com/pub/player/{username}/games/archives. Monthly multi-game PGN is at .../games/{YYYY}/{MM}/pgn (application/x-chess-pgn). Each JSON game object also has a pgn field. No API key is mentioned. ([source](https://www.chess.com/news/view/published-data-api); medium confidence; as of unknown (undated page))
- Chess.com rate rules: serial requests are unlimited, but parallel requests can receive 429 Too Many Requests. No numeric limit is published. Clients should send a recognisable User-Agent with contact info, and use ETag/Last-Modified and gzip. Refresh guidance conflicts: 12 hours in one place, 24 hours in another. ([source](https://www.chess.com/news/view/published-data-api); medium confidence; as of unknown)
- Chess.com terms for a personal app: data is read-only (no moves or commands sent). Apps must respect Chess.com IP (boards, piece designs, sounds, glyphs). Questions go to legal@chess.com. No personal-app terms are given; the User Agreement and Chess Terms were not opened. A Daily Puzzle republish needs a visible credit link. ([source](https://www.chess.com/news/view/published-data-api); medium confidence; as of unknown)
- Lichess user game export is GET /api/games/user/{username}. Accept header application/x-chess-pgn (default) or application/x-ndjson. Parameters include since, until, max, rated, perfType, moves, tags, clocks, evals, opening. Games are newest first. Authentication is optional: the spec lists OAuth2 but anonymous requests are allowed. ([source](https://raw.githubusercontent.com/lichess-org/api/master/doc/specs/tags/games/api-games-user-username.yaml); high confidence; as of lichess-org/api master at fetch time)
- Lichess rate limits: anonymous game export 25 games per second, OAuth2 30 games per second, own games 60 per second (throttled, may be lower). General rule: only make one request at a time, and on HTTP 429 wait about one minute. A User-Agent with a site, app name or email is required. ([source](https://raw.githubusercontent.com/lichess-org/api/master/doc/specs/lichess-api.yaml); high confidence; as of lichess-org/api master at fetch time)
- Syzygy 3-4-5 piece set totals 939.0 MiB: WDL 378.1 MiB plus DTZ 561.9 MiB (about 0.98 GB decimal). The 7-piece set is about 18 TB with 423,836,835,667,331 positions. ([source](https://www.chessprogramming.org/Syzygy_Bases); medium confidence; as of unknown; 7-piece figure from syzygy-tables.info)
- Fathom (probing code) is MIT: copyright (c) 2013-2018 Ronald de Man and (c) 2015 basil00. Ronald de Man probing code is described as released without restrictions; the generator is GPL v2. The tablebase files themselves have no stated licence. ([source](https://raw.githubusercontent.com/jdart1/Fathom/master/LICENSE); high confidence; as of jdart1/Fathom master at fetch time)
- Free-licence piece sets from lila COPYING.md (author, licence): cburnett (Colin M.L. Burnett, GPLv2+), merida (Armando Hernandez Marroquin, GPLv2+), mpchess (Maxime Chupin, GPL3+), pirouetti (pirouetti, AGPLv3+), letter (usolando, AGPLv3+), pixel (therealqtpi, AGPLv3+), rhosgfx (RhosGFX, CC0), chessnut (Alexis Luengas, Apache 2.0), Firi (James Faure, CC BY 4.0), kiwen-suwi (neverRare, CC BY 4.0), fantasy/spatial/celtic (Maurizio Monge, MIT), Staunton (James Clarke, MIT). ([source](https://raw.githubusercontent.com/lichess-org/lila/master/COPYING.md); high confidence; as of lila master at fetch time (2026-12-25))
- Piece sets in lila COPYING.md that are non-commercial only (flag for GPL/AGPL app): horsey (CC BY-NC-SA 4.0), california, caliente, maestro, fresca, cardinal, icpieces, gioco, tatiana, staunty, dubrovny, cooke, monarchy, minimal-warmth, chessboart (all CC BY-NC-SA 4.0), anarcandy, disguised (CC BY-NC-SA 4.0), xkcd (CC BY-NC-SA 2.5). Several non-free-table sets have unclear terms (alpha: personal non-commercial; chess7, companion, leipzig: freeware; shahi-ivory-brown: no modification; reillycraig, riohacha: no licence stated). ([source](https://raw.githubusercontent.com/lichess-org/lila/master/COPYING.md); high confidence; as of lila master at fetch time (2026-12-25))
- Lila sound sets: futuristic, nes, piano, sfx are AGPLv3+ by Enigmahack. lisp is CC BY-NC-SA 4.0 by EdinburghCollective. The 'other sounds' (listed as public/sound) appear under the non-free heading with no licence named. This is my inference from the section placement, not an explicit statement. ([source](https://raw.githubusercontent.com/lichess-org/lila/master/COPYING.md); medium confidence; as of lila master at fetch time (2026-12-25))
- chesskit-app/chesskit-swift: MIT licence. Latest release 0.17.0, published 2025-11-12. Repo pushed 2026-11-22, default branch master. Features in source: FEN and PGN and SAN parsers, legal moves, threefold repetition and fifty-move draws (Board.swift: .draw(reason: .repetition), .fiftyMoves). ([source](https://github.com/chesskit-app/chesskit-swift); high confidence; as of 2026-12-25)
- No perft test was found in chesskit-swift: all 17 test files on master were checked by grep for 'perft' with zero hits. The perft suite would need to be written for this project. ([source](https://github.com/chesskit-app/chesskit-swift/tree/master/Tests/ChessKitTests); high confidence; as of master at fetch time (2026-12-25))
- chesskit-app/chesskit-engine: MIT licence. Latest release 0.7.0, released 2025-09-15 (release published 2025-09-16). README lists bundled Stockfish 17 (GPL v3, sf_17 tag) and lc0 0.31.1 (GPL v3). Stockfish submodule is chesskit-app/Stockfish at commit 23f320bac6b554f6470d51f10b96613a7cd7b03d. NNUE nets are downloaded separately, not bundled. ([source](https://github.com/chesskit-app/chesskit-engine); high confidence; as of 2026-12-25)

**Not settled:**

- Chess.com exact rate-limit numbers: the docs publish none, only 'serial unlimited' and a 429 for parallel requests. Terms beyond read-only and IP respect (User Agreement, Chess Terms) were not opened.
- Chess.com refresh interval is contradictory in the page (12 hours vs 24 hours); not resolved.
- lichess.org/api returned 403 to WebFetch, so the Lichess numbers come from the raw OpenAPI spec files instead.
- Syzygy 3-4-5 size comes from a summarising fetch of chessprogramming.org, not verbatim; no GB/TB figure is given on that page. Licence of the tablebase files is not stated anywhere checked.
- Themes: the 77 non-Description strings in puzzleTheme.xml are an unverified count, not a confirmed theme list.
- Puzzle file freshness: the page says 2026-12-24, but the CDN Last-Modified header says 2026-12-01. Not reconciled.
- chess-openings LICENSE file returned 404, so CC0 rests on GitHub API metadata only.
- Stockfish 17 NNUE nets (nn-1111cefa1111.nnue, nn-37f18f62d772.nnue) were not checked for size or licence. The Stockfish submodule source was not opened to confirm the bundled version.
- lila piece set licence rows for riohacha and reillycraig, and for Staunton in public/images/staunton/piece, are blank or ambiguous; not resolved.

## Phase 4: architecture

### Engines and models

- Stockfish 19 ends the whole process when its network is missing or wrong: `go` and `perft` call `exit()`. ([source](https://github.com/official-stockfish/Stockfish/blob/sf_19/src/nnue/network.cpp); checked, by running it)
- Its tablebase code is shared by all engines in a process, and a comment in the source says this doesn't work with several. ([source](https://github.com/official-stockfish/Stockfish/blob/sf_19/src/engine.cpp); high confidence)
- Its strength limiter (1320 to 3190) is fitted against other engines, not people. ([source](https://github.com/official-stockfish/Stockfish/blob/sf_19/src/search.h); high confidence)
- Lichess's app builds Stockfish 19. It downloads the full network and also carries an unofficial 1.1 MB one that needs a modified engine. ([source](https://github.com/lichess-org/dart-multistockfish/blob/main/pkgs/multistockfish_light/UPDATING.md); high confidence)
- Core AI needs iOS 27 and macOS 27. Core ML isn't deprecated in the 27.3 SDK, though Apple's page sends the newest kinds of model to Core AI. ([source](https://developer.apple.com/documentation/coreml); checked)
- An Apple engineer said at WWDC26 that neural networks should use Core AI, and that Core ML stays for traditional machine learning. ([source](https://developer.apple.com/videos/play/wwdc2026/8121/); high confidence)
- An Xcode project that contains Core AI model files needs the separately downloaded Metal Toolchain. ([source](https://developer.apple.com/documentation/coreai/integrating-on-device-ai-models-in-your-app-with-core-ai); high confidence)
- Emula runs Maia-3 23M at full precision through Core ML: 4.9 ms a move and 95 MB of memory at peak on an iPhone 17. The first load after installing took about 3 s. ([source](https://github.com/fianchettolab/emula/blob/main/docs/maia3-perf.md); checked)
- Emula rejected its half-precision version of 23M. The worst error in a move's chance was 0.4 points in 100 against a limit of 0.1, and 3 points on the processor alone. The first choice matched in 41 of 41 and 40 of 41 positions. ([source](https://github.com/fianchettolab/emula/blob/main/Tools/maia3_export/manifest.json); checked)
- Lichess bots running Maia-3 79M against people, blitz / rapid: 600: 880 / 1000; 800: 1144 / 1139; 1000: 1290 / 1245; 1200: 1395 / 1458; 1400: 1478 / 1558; 1600: 1638 / 1649; 1800: 1716 / 1753; 2000: 1937 / 1920; 2200: 2207 / 2129, from only 38 and 45 games. Their pages don't say how moves are drawn. ([source](https://lichess.org/@/maia3-79m_1200); checked)
- The original project's own engine draws moves by chance unless told otherwise. It also repeats the current position instead of using the real history, unless told otherwise. ([source](https://raw.githubusercontent.com/CSSLab/maia3/main/maia3/uci.py); checked)
- ChessGoals' conversion table starts at 500 in Chess.com blitz, which it equates to 815 in Chess.com rapid, 1090 in Lichess blitz and 1290 in Lichess rapid. Its stated spreads are ±115, ±70 and ±90 for the last three. ([source](https://chessgoals.com/rating-comparison/); checked)
- LevelRL, a separate project, reports the same gap at the low end: 890, 1111 and 1289 in blitz for settings 600, 800 and 1000. It got the 79M model down to about 600 with a more random draw, and no higher than about 2440. Its scale is fitted to the bots' ratings. ([source](https://github.com/Honkware/levelrl); medium confidence)
- The model page for Maia-3 23M says "CC BY 4.0 (paper); see repo for code/weights license". The repository is AGPL v3. ([source](https://huggingface.co/UofTCSSLab/Maia3-23M); high confidence)
- Section 13 of both GPL v3 and AGPL v3 allows combining the two. ([source](https://www.gnu.org/licenses/gpl-3.0.txt); checked)
- ChessQ V6 Nano for Core ML is a 23,339,061-byte ZIP. It needs a close crop of the board and doesn't say which side White is on. The larger Lite version, 62,776,989 bytes, is said to handle both. The author tested on a Mac only. ([source](https://huggingface.co/joelseytre/chessq-lite/raw/main/COREML.md); checked)
- Lichess's GPL app downloads a larger ChessQ model (35.9 MB) from its own server on first use and checks its fingerprint. ([source](https://github.com/lichess-org/mobile/blob/main/lib/src/model/board_editor/board_vision.dart); checked)
- The FSF's GPL questions say that where one program ends and another begins is a legal question for judges. Nothing there covers a GPL app loading a non-free model. ([source](https://www.gnu.org/licenses/gpl-faq.html#MereAggregation); medium confidence)
- The free (MIT) alternative got 85% of squares right on a wooden set it hadn't seen. ([source](https://huggingface.co/cstr/chess-board-photo-onnx); checked)

### Saving and sync

- SwiftData with iCloud settles conflicts by itself, and the last writer wins. ([source](https://developer.apple.com/videos/play/wwdc2019/202/); medium confidence, statement from 2019 with nothing newer found)
- An app can't control when that sync runs. ([source](https://developer.apple.com/documentation/technotes/tn3164-debugging-the-synchronization-of-nspersistentcloudkitcontainer); high confidence)
- CKSyncEngine schedules and retries, and leaves conflicts to the app. A batch holds up to 250 records, and a record up to 1 MB. ([source](https://developer.apple.com/documentation/cloudkit/cksyncengine); checked in the SDK)
- iCloud deletes a record by its ID alone, without comparing versions, so a deletion can wipe out a newer change. (SDK 27.3; checked in the headers, not run)
- When someone deletes the app's data in iCloud settings, Apple says to delete the local cache and not send it again. ([source](https://developer.apple.com/documentation/cloudkit/cksyncengine); checked in the SDK)
- An app in development can use either iCloud environment. Resetting the development one removes all its records. The layout has to be copied to production once by hand. Fields there can be added but not removed. ([source](https://developer.apple.com/documentation/cloudkit/deploying-an-icloud-container-s-schema); checked)
- Free developer accounts have no iCloud. ([source](https://developer.apple.com/help/account/reference/supported-capabilities-ios); high confidence)
- Opening an iCloud container without the matching permission closes the app. ([source](https://github.com/superuser404notfound/Sodalite/issues/274); medium confidence, not reproduced)
- Apple says CKSyncEngine usually syncs within a few seconds and gives no guarantee. ([source](https://developer.apple.com/videos/play/wwdc2023/10188/); high confidence)
- iOS 26.4 stopped delivering iCloud change notices for a while. ([source](https://mjtsai.com/blog/2026/04/01/cloudkit-problems-with-ios-26-4/); medium confidence)
- With Advanced Data Protection, iCloud's encrypted fields are end-to-end encrypted. An existing field can't be made encrypted later. ([source](https://support.apple.com/en-us/102651); high confidence)
- GRDB 7.12.1 is MIT-licensed and brings no other packages. ([source](https://github.com/groue/GRDB.swift); checked)
- It uses SQLite's "normal" safety setting, where a power cut can undo the last saved change but can't damage the file. ([source](https://www.sqlite.org/pragma.html#pragma_synchronous); checked)
- An app installed from Xcode works for 365 days with a paid developer account, seen in the profiles on this Mac, and for 7 days with a free one. ([source](https://developer.apple.com/support/compare-memberships/); checked)
- sqlite-data 1.13.0 lists 16 packages, has one fixed conflict rule, and has open reports of lost data that nobody here has reproduced. ([source](https://github.com/pointfreeco/sqlite-data/issues/593); medium confidence)
- GitHub blocks files over 100 MiB. Files attached to a release have no download limit. ([source](https://docs.github.com/en/repositories/working-with-files/managing-large-files/about-large-files-on-github); high confidence)

### Mac to iPhone

- Apple's guide for leaving Multipeer Connectivity recommends certificates on both sides. Shared passwords work only with the older API and not with TLS 1.3. ([source](https://developer.apple.com/documentation/technotes/tn3213-moving-from-multipeer-connectivity-to-network-framework); checked)
- Peer-to-peer Wi-Fi is off until an app asks for it, and Apple says to stop searching once a device is chosen. (same source; high confidence)
- Finding devices needs Local Network permission on both systems, and so does announcing one. The question appears the first time an app does either. No API tells an app whether it has the permission, but a refused search reports it. ([source](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy); high confidence)
- A connection can't outlive the app being suspended. ([source](https://developer.apple.com/forums/thread/740698); high confidence)
- iCloud Keychain can carry keys between one person's devices, end-to-end encrypted. Apple gives no figure for how fast. ([source](https://support.apple.com/guide/security/secure-keychain-syncing-sec0a319b35f/web); high confidence)
- CryptoKit has no ready-made way to turn a short typed code into a safe key. (SDK 27.3; checked)
- FIDE's online rules keep the clock running when a player disconnects. This app stops it, because both devices are yours. ([source](https://handbook.fide.com/chapter/OnlineChessRegulations); high confidence)

### Puzzles and reviews

- Lichess treats a puzzle attempt as one Glicko-2 game against the puzzle. ([source](https://github.com/lichess-org/lila/blob/master/modules/puzzle/src/main/PuzzleFinisher.scala); high confidence)
- Glicko-1's formulas, including how uncertainty grows during a break. ([source](https://www.glicko.net/glicko/glicko.pdf); high confidence)
- No study of chess players settles the best success rate. An arithmetic trainer for children aims at 75%. ([source](https://www.ebi.ac.uk/europepmc/webservices/rest/PMC10299571/fullTextXML); medium confidence)
- About 2.85 million puzzles have a popularity of 85 or more, 300 plays and a deviation of at most 90, estimated from 1.4% of the file. ([source](https://database.lichess.org/lichess_db_puzzle.csv.zst); medium confidence)
- Lichess fitted its winning-chance formula on 75,000 positions from rapid games between players above 2300. ([source](https://github.com/lichess-org/lila/pull/11148); high confidence)
- Lichess's accuracy method, which is harsh on very short games. ([source](https://github.com/lichess-org/lila/blob/master/modules/analyse/src/main/AccuracyPercent.scala); high confidence)
- Lichess's puzzle tagger assumes a forced, engine-checked line and is AGPL v3. ([source](https://github.com/ornicar/lichess-puzzler/blob/master/tagger/cook.py); high confidence)

### Measured by Claude on a MacBook Air (M4, 16 GB, macOS 27.4)

| Test | Result |
|---|---|
| Stockfish 19, 3 million positions | 2.4 s with 1 thread, 1.2 s with 2, 0.63 to 0.74 s with 4 |
| Stockfish 19, 50 game positions at 300,000 each, one after another | 10.6 s with 1 thread, 5.4 s with 2, 2.9 s with 4 |
| The same 50, side by side with one thread each | 5.2 s with 2 searches, 3.1 s with 4 |
| Ten key moments at 3 million with three lines, 4 side by side | 7.2 s |
| The same 50 a second time | With 4 threads on one position, 48 scores and 6 best moves changed. Side by side, none. |
| Stockfish 19, memory in an app's sandbox | 281 MB for 1 search. Separate engines: 444 MB for 2, 770 MB for 4. Sharing one network: 328 MB for 2, 424 MB for 4. |
| Memory after closing | Stays at the same figure, but doesn't grow over three rounds of opening and closing |
| Stockfish 19, faulty network file | Missing or cut in half: refused by our own layer, app keeps running. Four wrong bytes: not noticed. |
| Stockfish 19, impossible positions | Refused when called directly. Through its text commands, they end the process. |
| Stockfish 19, move counts | Start position to depth 5 and Kiwipete to depth 4 correct |
| Checking the network file's SHA-256 | 0.03 to 0.06 s for 98.5 MB |
| Claude's rebuild of Maia-3 against answers recorded from the original code | 402 of 402 the same for both sizes, with no measurable difference |
| Maia-3 23M, half precision, Neural Engine, against the same answers | Same first move 399 of 402, worst error 0.64 points in 100, 1.1 ms a move, 1.1 s to load, 46 MB |
| The same on the processor alone | Same first move 395 of 402, worst error 3.3 points |
| Maia-3 5M, half precision, Neural Engine, against the same answers | Same first move 401 of 402, worst error 0.79 points, 0.48 ms a move, 11 MB |
| Maia-3 23M against itself, 200 games each | 800 v 600: +177 ± 25. 1200 v 800: +220 ± 27. 1600 v 1200: +158 ± 26. 2000 v 1600: +228 ± 29 |
| Maia-3 23M v 5M, 150 games each | +23 ± 27 at 1000, +83 ± 28 at 1600 |
| Always playing Maia-3's first choice, setting 1200 | +272 ± 30 over drawing by chance |
| Maia-3 23M against itself, won games (a side at least five pawns ahead), 110 games each | Won 65% at 800, 70% at 1200, 91% at 1800. Stalemates: 13 of 80, 10 of 70, 4 of 80. |
| The same, leaving out moves that stalemate or repeat a third time | Won 75%, 85% and 94%. No stalemates. |
| Review labels against 3 million positions, all 595 moves of eight games | 95.8% the same at 100,000, 96.3% at 300,000, 96.8% at 600,000. Among moves either search flagged, 81% at 300,000. None of 69 mistakes and blunders called fine. |
| Encrypted connection, both ends on this Mac | 14 ms to the first answer, 0.12 ms a message, unknown key refused |
| chesskit-swift, six standard test positions | All 518,468 positions correct |
| Finding an unseen puzzle, made-up collection of 150,000 | 4.1 ms for any theme, 0.4 ms for one theme (middle values) |

The eight games behind the review test were played by Maia-3 against itself at ratings from 800 to 1800. The test compares Stockfish with itself, not with the truth. The original Maia-3 answers were [recorded by the Emula project](https://github.com/fianchettolab/emula/tree/main/Tools/maia3_export/fixtures).

**Not settled:**

- Nothing was run on an iPhone. No figures were found for Maia-3 23M on an iPhone 16, and none for battery use anywhere.
- Whether this Mac and iPhone find each other without a shared network.
- How quickly iCloud Keychain passes a key from one device to the other.
- How the public Maia-3 bots draw their moves. Lichess wouldn't hand out their games to an automatic request. If they always play their first choice, our labels are about 270 points too high.
- How our smaller version compares with theirs against people.
- How often real players at 800 to 1200 stalemate a beaten opponent.
- Whether iCloud announces changes to builds started from Xcode that use the permanent area.
- How well Maia-3's chances match what players at 600 to 2000 really do.
- Whether engine strength differences carry over to games against people.

## Phase 5: data and systems design

Gathered on 2026-12-26: three research agents, and Claude's own measurements on real games and in simulations. Four reviewers then checked the two data documents. Confidence is marked as above.

### Labels and reasons

- Chess.com's bands for the winning chance a move loses, out of 100: inaccuracy 5 to 10, mistake 10 to 20, blunder 20 or more. They depend on the player's rating, in a way it doesn't publish. ([source](https://support.chess.com/en/articles/8572705-how-are-moves-classified-what-is-a-blunder-or-brilliant-and-etc); medium confidence, read through a search tool because the site refuses automatic requests)
- Lichess uses 5, 10 and 15 on the same scale. ([source](https://raw.githubusercontent.com/lichess-org/lila/master/modules/tree/src/main/Advice.scala); high confidence)
- Chesskit and En Croissant, two open-source apps, use 5, 10 and 20. ([Chesskit](https://raw.githubusercontent.com/GuillaumeSD/Chesskit/main/src/lib/engine/helpers/moveClassification.ts), [En Croissant](https://raw.githubusercontent.com/franciscoBSalgueiro/en-croissant/master/src/utils/score.ts); high confidence)
- Nobody publishes numbers for Miss, Great or Brilliant on Chess.com. Open tools ask for a sacrifice, a good position afterwards and no easy alternative. (same sources; high confidence)
- A study predicted which moves people had marked as brilliant with 79% accuracy, partly from how unlikely the move looked to Maia. ([source](https://arxiv.org/html/2406.11895v1); high confidence)
- Lichess's puzzle maker calls a position a puzzle if the best move is 35 points better than the second. ([source](https://raw.githubusercontent.com/ornicar/lichess-puzzler/master/generator/generator.py); high confidence)
- Its rules for themes describe a relation on the board, such as a pin or an exposed king. They don't prove that it wins anything. ([source](https://raw.githubusercontent.com/ornicar/lichess-puzzler/master/tagger/cook.py); high confidence)

### Puzzles

- Practice with gaps beats practice in one go (g = 0.74). Growing gaps are no better than equal ones (g = 0.034). (Latimier and others 2021, [ERIC](https://api.ies.ed.gov/eric/?search=title%3A%28meta-analytic+review+spacing+retrieval+practice%29+AND+Latimier&format=json); high confidence, studies of facts and concepts, not chess)
- Lichess drops a missed puzzle after one correct repeat and doesn't schedule repeats. ([source](https://github.com/lichess-org/lila/blob/master/modules/puzzle/src/main/PuzzleReplay.scala#L65); high confidence)
- Its daily puzzle is picked from those rated 2150 to 2300. ([source](https://github.com/lichess-org/lila/blob/master/modules/puzzle/src/main/DailyPuzzle.scala#L38); high confidence)
- No study was found on repeating the same chess position. (medium confidence)

### How games end

- FIDE: positions are the same if the same side is to move and all possible moves are the same, including castling rights and en passant captures. Running out of time is a draw if the opponent can't mate by any series of legal moves. ([source](https://handbook.fide.com/chapter/E012023), articles 9.2.3 and 6.9; high confidence)
- Lichess tests a time-out by material. python-chess uses the same test. ([Lichess](https://github.com/lichess-org/scalachess/blob/master/core/src/main/scala/InsufficientMatingMaterial.scala#L35), [python-chess](https://github.com/niklasf/python-chess/blob/master/chess/__init__.py#L2537); high confidence)
- lichess-bot offers and accepts draws only at ten or fewer pieces with ten level scores in a row, and doesn't resign by default. ([source](https://github.com/lichess-bot-devs/lichess-bot/blob/master/config.yml.default#L32); high confidence)
- PGN has no word for resignation, repetition or stalemate. Chess.com writes a sentence such as "won by resignation", Lichess writes "Normal". ([PGN](http://www.saremba.de/chessgml/standards/pgn/pgn-complete.htm), [Lichess](https://github.com/lichess-org/lila/blob/master/modules/game/src/main/PgnDump.scala); high confidence, Chess.com's from two public files only)

### iCloud and the database

- An encrypted field must be encrypted from the start. ([source](https://developer.apple.com/documentation/cloudkit/encrypting-user-data); checked)
- Apple's documents name different limits for one batch: 200, 250 and 400 records, and 2 MB. CKSyncEngine doesn't split a batch that's too large. (SDK 27.3 headers; checked)
- Apple doesn't promise an order for fetched changes. It asks apps to save its sync state together with the data. (same source; checked)
- Apple's documents disagree about encryption resets: one says to delete the local data, another to upload it again. ([one](https://developer.apple.com/documentation/cloudkit/encrypting-user-data), the other in the SDK's headers; checked)
- Nothing found says how long Apple remembers deletions for a device that stays offline. The design doesn't depend on it, because the app never deletes records in iCloud. (medium confidence)
- Copying a database file that's in use can damage the copy. SQLite's `VACUUM INTO` makes a safe one. ([source](https://www.sqlite.org/howtocorrupt.html); high confidence)
- GRDB can tell whether a database was changed by a newer app. The app has to ask before it updates anything. ([source](https://github.com/groue/GRDB.swift/blob/master/GRDB/Migration/DatabaseMigrator.swift); high confidence, read, not run)

### Measured on real games

The games come from the first 60 MB of [Lichess's file for November 2026](https://database.lichess.org/): rated games, without bots. Ratings are converted with ChessGoals' table: Chess.com rapid 800, 1000, 1200, 1500 and 1800 is about 1280, 1430, 1580, 1790 and 2015 in Lichess rapid, and about 1080, 1230, 1380, 1620 and 1880 in Lichess blitz. Maia-3 learned from blitz games, so it needs the second row.

| Question | Sample | Result |
|---|---|---|
| How do games end? | 4,000 rapid games each at about 800 to 1000 and 1000 to 1200 on Chess.com | Resignation 56 and 57%, mate 31 and 29%, time 10 and 11%, repetition 1.1 and 1.7%, stalemate 1.1 and 0.8% |
| How often does a side five pawns ahead win? | The same games | 84 and 86% |
| Stalemate among games played out from there | The same games | 4.8 and 4.6%. Below 800: 6.3%. |
| What does a side three pawns ahead score? | 6,112 games with Stockfish scores | 63% at 800 to 1000, 68% at 1000 to 1200. Lichess's formula says 75%. |
| Labels with limits 5, 10, 20 | 120 rapid games at 800 to 1200, Stockfish at 400,000 positions | For each player and game: 2.9 inaccuracies, 2.1 mistakes, 1.9 blunders. With 15 as the last limit: 2.9, 1.3, 2.7. |
| Does the new limit need a bigger search? | 385 moves from Phase 4's test, 300,000 positions against 3 million | No. 95.8% get the same label, as before. |
| Labels in the app's order, with Missed win first | The same 120 games | 2.9 inaccuracies, 1.9 mistakes, 1.7 blunders, Missed win one in 3 games, Best about 4 a game |
| Praise labels | The same 120 games; Brilliant on 1,529 games | Strong one in 4.6 games, Brilliant one in 39. A search of 3 million positions agrees with 45 of 52 and 67 of 78 of them. That leaves one in 5.3 and one in 46. |
| Which slips can be explained? | 1,660 slips from the 120 games | A mate or material: 74% of blunders, 46% of mistakes, 40% of inaccuracies. A mate or a named pattern: 43, 16 and 12%. |
| Do "exposed king" and "weak pawn" explain the rest? | The same games | They fire on 17 and 16% of the other mistakes, but also on 7 and 10% of good moves |
| Puzzles from your own games | The same games | 28% of sides get at least one |
| Draw offers | 1,039 real offers, Stockfish at 150,000 positions | The rule accepts 21%, people accepted 9%. It accepts all 120 positions that were late and level. |
| When do people resign? | 829 and more games that ended by resignation | Middle value: a winning chance of 2 to 3 in 100 |

### Measured with the computer opponent

| Test | Result |
|---|---|
| Stalemate chance times 0.25 when five or more points ahead, 700 positions for each setting | Stalemates in played-out games: 6.9% at 800, 3.7% at 1000, 3.2% at 1200, 3.0% at 1600. Won: 73, 79, 86, 84%. |
| The same without the rule | 13.1, 10.7, 7.9, 6.2% |
| Styles against natural, 300 to 400 games each at 1000 and 1600 | Aggressive +17 (−17 to +50) and +2 (−32 to +35). Solid +9 (−25 to +42) and −2 (−35 to +31). Tricky +44 (+4 to +85) and +57 (+19 to +97). |
| What the styles change, for 100 moves | Aggressive: 16.2 checks instead of 11.9 at 1000, 14.3 instead of 10.0 at 1600. Solid: 4.6 even trades instead of 3.0, and 5.0 instead of 3.2. |
| Twice the effect | Aggressive −35 (−67 to −3). Solid +10. |
| Missed puzzles, simulated for a year at ten new ones a day | 4.2 a day come back if one solution is enough, 8.8 with two, 12.7 with three |
| Strength estimate, 4,000 simulated players | After ten counted games: ± 110, right for 69 to 72 in 100. An average label error of 120 falls to about 84 with your Chess.com rating. |

### Simulated sync and device link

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

| Database on the Mac, ordinary SQLite | 5,000 games, 15,000 attempts | 20,000 games, 60,000 attempts |
|---|---|---|
| File | 45 MB | 182 MB |
| First 50 games of the list | 0.2 ms | 0.2 ms |
| Search | 0.1 to 0.4 ms | 0.4 to 0.5 ms |
| A game with its review | 0.03 ms | 0.04 ms |
| All puzzle attempts | 30 ms | 138 ms |
| Saving a move | 0.3 ms, slowest 42 ms | 0.2 ms, slowest 6 ms |
| Safety copy | 2.1 s | 2.1 s |
| Rebuilding the lists, in Python | 2.3 s | 2.6 s |

A game takes 1.1 KB, or 6.6 KB with its review. The largest took 14.8 KB. The Mac was busy with other work during this test.

**Corrected during this phase:** Claude's first index of the real games misread 1.5% of them. Everything above was counted again with the corrected one.

### Pairing by code

- The app follows the scheme behind Bluetooth's comparison of six digits: one side commits to its random number before it sees the other's. That's what stops someone in between from trying numbers until the digits match. ([source](https://arxiv.org/abs/2006.16921); checked. The app's own version is untested.)
- Bluetooth's digits cover only one coordinate of each public key, which has been criticised. The app covers the whole key. (medium confidence for the criticism, read in search results only)

**Not settled:**

- Nothing has run in the real iCloud, on the iPhone or between two devices. GRDB hasn't been run either. Sync and the device link were simulated separately, never at the same time.
- Which fields iCloud sends when an older app saves a record. The design avoids the question with a single field.
- What Apple's sync does when your iCloud storage is full, and how long its change history lasts.
- How the rule for resigning feels, and whether you notice the styles.
- Whether the labels suit games from Chess.com as well as they suit games from Lichess.

## Phase 6: performance

Gathered on 2026-12-26: three research agents, and Claude's own measurements on your iPhone 16 and MacBook Air with a throwaway app. Four reviewers then checked the performance strategy. Confidence is marked as above. "Checked" means that Claude read the page itself.

### Apple's own figures and rules

- Delay from late frames: up to 10 milliseconds per second is good, up to 25 a warning, up to 50 critical. ([source](https://developer.apple.com/documentation/xcode/understanding-hitches-in-your-app); checked)
- A lag of 50 milliseconds may be noticeable while dragging. A pause of about 50 to 100 milliseconds or more starts to feel like the app is stuck. ([source](https://developer.apple.com/documentation/xcode/understanding-user-interface-responsiveness); checked)
- First frame within 400 milliseconds. ([WWDC 2019](https://developer.apple.com/videos/play/wwdc2019/423/); medium confidence, from a talk seven years old, no newer figure found)
- iOS 27 counts the Neural Engine's memory as the app's and restricts its use in the background. ([release notes](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27-release-notes); checked)
- Any use of the Neural Engine in the background needs a special entitlement. ([source](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.background-tasks.continued-processing.inference); checked)
- Work that continues in the background has to be started by the user and shows its progress. ([source](https://developer.apple.com/documentation/backgroundtasks/performing-long-running-tasks-on-ios-and-ipados); high confidence)
- In the "serious" heat state, apps should use less processor time. In "critical", only what the user needs. (SDK header NSProcessInfo.h; checked)
- Low Power Mode slows the processor and pauses optional background work. ([source](https://developer.apple.com/documentation/foundation/processinfo/islowpowermodeenabled); checked)
- Power Profiler shows the use of the whole device as a share of the battery per hour, and zero while it charges. ([source](https://developer.apple.com/documentation/xcode/measuring-your-app-s-power-use-with-power-profiler); checked)
- CKSyncEngine's timing is "indeterminate". Under good conditions it syncs "relatively quickly", with low battery later. A batch holds at most 250 records. ([source](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5); checked)
- XCTest can compare results with a stored baseline, but has no measure for energy. ([source](https://developer.apple.com/documentation/xcode/writing-and-running-performance-tests); high confidence)

### Other sources

- About 0.1 seconds feels immediate, 1 second keeps a train of thought, 10 seconds holds attention. ([source](https://www.nngroup.com/articles/response-times-3-important-limits/); high confidence)
- Lichess's app uses one thread by default and closes the engine after a minute in the background. ([source](https://github.com/lichess-org/mobile/tree/272c59a58284cb3646a6259669f8724af4ec3f67/lib/src/model/engine); high confidence)
- Stockfish loads its network into memory of its own when the system's sandbox doesn't let it share. ([source](https://raw.githubusercontent.com/official-stockfish/Stockfish/sf_19/src/shm_unix.h); high confidence, read, not run)
- SwiftUI's drag gesture starts after 10 points unless told otherwise. ([source](https://developer.apple.com/documentation/swiftui/draggesture); high confidence)
- The iPhone 16 has a 3,561 mAh battery, the MacBook Air 53.8 Wh. ([iPhone, EU label](https://eprel.ec.europa.eu/fiches/smartphonestablets20231669/Fiche_2251146_EN.pdf), [Mac](https://support.apple.com/en-us/122209); high confidence)

### Measured on the iPhone 16 (iOS 27.4)

Stockfish 19, for each number of searches at once, on a cable and starting cool:

| Priority | Searches | Million positions a second | Energy for a million | Power |
|---|---|---|---|---|
| Full | 1 | 1.06 | 3.29 J | 3.5 W |
| Full | 2 | 1.66 | 2.55 J | 4.2 W |
| Full | 4 | 2.23 | 1.86 J | 4.1 W |
| Full | 6 | 2.70 | 1.59 J | 4.3 W |
| Saving | 4 | 1.12 | 0.95 J | 1.1 W |
| Background | 4 | 0.43 | 0.54 J | 0.2 W |

- The saving and background priorities ran on the efficiency cores only. Six searches there were no faster than four.
- One review of a real 40-move game: 19.7 seconds and 95 J at full speed, 65.1 seconds and 29 J in the saving mode, 39.4 seconds and 52 J in Low Power Mode with a hot phone.
- Seventeen reviews without a break, unplugged: 20.5 seconds for the first, 22.3 for the fourth, 25.6 for the sixth, 27.7 for the eleventh, 29.0 for the last. iOS reported "fair" from the sixth and "serious" from the eleventh. Memory went from 497 to 498 MB.
- Battery use of the whole phone at 41 to 42% brightness, without the cable: still board 5.1% an hour (43 seconds counted), a game with a move every five seconds 5.2% (162 seconds), reviews 43.9% (47 seconds). Each review by itself, in one recording: about 58% an hour for 21 seconds, 48% for 24 and 36% for 29. That's 0.34, 0.31 and 0.29% of the battery.
- Maia-3 with 23 million parameters: 1.4 milliseconds in a row, 5.7 when asked every two seconds. With 5 million: 0.6 and 3.8, and 398 of 400 first choices matched.
- Late frames: none in 125 seconds of movement by the app's own count, and none in two recordings with Apple's Animation Hitches tool.
- Dragging by hand, 600 samples: 8.7 milliseconds from the touch to our code, 28.8 to the next frame. 95 of 100 were under 25.7 and 45.4.

### Measured on the MacBook Air (M4, macOS 27.4)

| Priority | Searches | Million positions a second | Energy for a million |
|---|---|---|---|
| Full | 1 | 1.19 | 5.07 J |
| Full | 4 | 4.18 | 4.60 J |
| Full | 6 | 4.61 | 3.84 J |
| Full | 8 | 5.23 | 3.45 J |
| Saving | 6 | 2.51 | 2.15 J |

- The same review: 11.8 seconds and 202 J with four searches, 10.4 seconds and 147 J with eight, 25.6 seconds and 80 J with six in the saving mode.
- Other programs were open during these tests, so the figures vary by a few percent.
- With Maia-3 loaded, a review used 542 to 548 MB. Maia-3 needed 0.1 seconds for its 81 positions, also in a hidden app.
- After 55 to 65 seconds of reviews without a break, macOS held the test app back while it wasn't in front: one review took 28 to 52 seconds instead of 12 to 14, on the efficiency cores. That happened three times, once although the app had announced the work with `beginActivity`. Stockfish on its own, without an app, lost only about 20% in 105 seconds. An app in front wasn't tested for that long, and the cause isn't proven.
- The memory remedy: large blocks come straight from the system and go straight back. Six searches used 449 MB, and 177 after closing them. Without it, the figure stayed at 438. One and four searches ran at the same speed as before, within 2%.

### Measured between the two

- Over home Wi-Fi in one room, with small encrypted test messages: the iPhone found the Mac after 0.02 seconds once both had allowed it, and connected in 0.03 to 0.13. The very first time took five seconds, which includes tapping Allow.
- There and back: usually 6 milliseconds. 95 of 100 were under 88 to 92, the slowest took 244. In a second run, one answer took 65 seconds, around the time the Mac's test window closed.

### Match against the public bots' Maia-3

500 games at each setting, both sides drawing moves by chance, ours with the rule for won games. Positive means ours scored better:

| Setting | 600 | 800 | 1000 | 1200 | 1400 | 1600 | 1800 | 2000 | 2200 |
|---|---|---|---|---|---|---|---|---|---|
| Rating points | +22 | +16 | −18 | −15 | −31 | −13 | −4 | −32 | −44 |
| Uncertainty (95%) | 28 | 28 | 29 | 29 | 30 | 29 | 29 | 29 | 29 |

- A straight line through all nine gives +13 at 600, 0 at 1000 and −39 at 2200. The average is −12 ± 10.
- No official test answers exist for the 79-million version. Our copy of it uses the published settings and the same code that matched the original in 402 of 402 positions for 23 million.

## Phase 7: roadmap

Gathered on 2026-12-26 by Claude alone. Four reviewers then checked the roadmap, and their 44 findings are worked in.

- Apple warns about iCloud containers: "You can't delete a container ID so choose the string carefully." ([Xcode help](https://help.apple.com/xcode/mac/current/en.lproj/devcae40ccb9.html); checked)
- A container can reportedly be hidden in Apple's CloudKit Console. (search summary of Apple's forum, low confidence, the pages couldn't be read)
- An app in development can use either of Apple's two iCloud areas. Record types and fields can't be deleted once they're in the permanent one. ([Apple](https://developer.apple.com/documentation/cloudkit/deploying-an-icloud-container-s-schema); checked)
- Developers report that iCloud's announcements sometimes don't arrive, also for apps installed from Xcode. No official statement was found. (forum threads, low confidence)
- Lichess's puzzle file of 1 December 2026 is 311,006,374 bytes. (checked with the server)
- **The time estimate** rests on one figure. The files of the throwaway app in Phase 6 were written between 13:29 and 14:34, including its measurements on both devices.
- The programs and results of Phases 4 to 6 are now kept in [docs/experiments](../experiments/README.md).

## Phase 8: specification

Gathered on 2026-12-26 by Claude. Four reviewers then checked the specification against the brief, the other documents, testability and clarity. Claude checked their 34 findings and worked them in.

- **The name:** no chess app called Mateo turned up on the App Store in the United States, the United Kingdom and Spain, on GitHub or in a web search. Other apps called Mateo exist, for example in education and food. This wasn't a trademark check.
- **Three best lines:** in 30 positions from real games, a search of 1,000,000 positions on one thread took 0.66 seconds on the Mac (median), at most 0.84. (measured)
- **Reasons for good moves:** Claude searched 78 brilliant and 48 strong moves from real games again with 3,000,000 positions. 67 and 41 kept their label. The rules for slips, applied to the best and the next best line, proved a reason for 40 and 27 of them. (measured, not yet checked by a second program)
