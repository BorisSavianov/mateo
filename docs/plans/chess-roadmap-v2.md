# Mateo: the road to 2.0

Status: approved by you on 1 January 2027 (D-085). Nothing in it is built until you ask.

IDs such as D-015 refer to the [decision log](chess-decision-log.md). The road to 1.0 is in the [first roadmap](chess-roadmap.md).

## 1. In short

**2.0 is a coach that knows your games.** It finds the mistake you repeat, teaches it, practises it with you and says honestly whether it faded.

| Release | Theme | Window | Confidence |
|---|---|---|---|
| 1.1 | Play a friend, on every screen, in two languages | 1 to 14 February 2027 | SharePlay and Bulgarian low, iPad and Duo medium, VoiceOver high |
| 1.2 | Your games come in | March to mid-April 2027 | Medium |
| 1.3 | More mistakes explained | Mid-April to early June 2027 | Medium |
| 1.4 | One habit, from finding to checking | June to September 2027 | Low |
| 2.0 | The coach | When its conditions are met, not before the end of 2027 | Low |

**Why this order.** A habit can only be named if the mistake behind it has a reason, and it can only be measured over many games. So the games come first, then the reasons, then the habit. Two experiments before 1.2 show whether the idea holds.

**3.0 is about craft.** Ideas that only polish wait for it.

## 2. Where Mateo stands

Checked against the code on 1 January 2027, at version 1.0.2.

- **Tests:** the 833 module tests ran without a failure on the Mac. Two suites and eleven tests are skipped unless asked for. The app and screen tests were not run for this roadmap.
- **Used on real devices,** as reported on 1 January 2027: playing, reviews, puzzles and the chess clock over about a week, iCloud sync and scanning, and Learn for its first day. No counts were kept, such as wrong squares in scanned photos. VoiceOver has not been tried by ear.

**What is strong**

- Reasons appear only when they can be proved (D-015), and a second program checks them.
- Saved games are well protected. A record from a newer version is held back, never overwritten.
- It is free without daily limits. [Chess.com's free tier](https://support.chess.com/en/articles/8562418-what-does-each-level-of-premium-membership-get-you) gives one full review a day.

**What is weak**

- The opponent no longer sets Mateo apart. [Lichess 0.28.1](https://github.com/lichess-org/mobile/releases/tag/v0.28.1) brought offline Maia opponents in September 2026.
- On 120 real games, 74% of blunders and 46% of mistakes got a proven reason (R-005). The reading of 1.0.2 speaks on 83% of quiet slips, but describes a plan and doesn't prove a mistake ([results](../experiments/learn/gate.md)).
- "What keeps happening" looks at 30 games and leads only back to the moments. Learn and the puzzles don't know what it found. None of the twelve lessons is about unprotected pieces, forks or mates.
- Releasing is fragile. On 1 January the newest release had no disk image, so the download link failed, and one speed test failed on GitHub's machine.

**What others offer.** [Chessful](https://apps.apple.com/us/app/id6761336870) lists plain-language reasons, 156 lessons and training from your own mistakes, with daily limits in its free plan. None of the five store listings we read on 1 January (Chess.com, Lichess, Chessful, [BEST CHESS](https://apps.apple.com/us/app/id6846323871) and [Gambito](https://apps.apple.com/us/app/gambito/id6760430432)) claims to measure whether a repeated mistake faded. Listings are the makers' own words, and we haven't used the apps.

## 3. What 2.0 is

**The promise:** Mateo knows what you keep getting wrong, helps you with it, and tells you the truth about whether it worked.

**Whom it is for:** players who know the rules and want to improve, first those rated about 800 to 1400.

**What never changes:** free, offline, no accounts, calm. No payments, tracking, streaks, notifications or server. The internet is used only for iCloud if you switch it on, Game Center if you're signed in, and what you ask for by pressing a button.

**The number 2.0 is used only when all of this is true:**

1. **The loop is whole.** On iPhone, iPad and Mac, each of these leads to the next by a press: your games, a habit, its lesson, its puzzles, its result. iPad is checked in the simulator.
2. **It worked once.** One habit, chosen in advance, became rarer by the rule below.
3. **It is honest.** The second program checks reasons, habit counts and verdicts, and refutes none. 50 of the coach's sentences, read by hand, hold no false one.
4. **Every habit it can name has a way to work on it:** a lesson or a set of puzzles.
5. **Nothing is lost.** Updating from 1.0.0 and from every later store version keeps all games. Devices on different versions sync without damage.
6. **The limits hold** on the real iPhone and Mac, measured again ([performance](chess-performance.md)).
7. **Four weeks of ordinary use** pass without a lost game or a fault that stops you.

Good reviews or a feature in the App Store would be welcome. They are not conditions, because they are not ours to decide.

### When a habit counts as faded

Written down before the first habit is chosen, so that it can't be bent later.

- **A habit is broad.** The app knows more than 30 kinds of mistake, each too rare to measure alone. They are joined into three to five habits, such as "left something to be taken" or "walked into a double attack". A mistake without a named pattern belongs to none.
- **The unit is a game** in which the habit occurred at least once. Games are of one kind, such as rapid.
- **Before:** about 200 earlier games. The habit is chosen from the older 100, and the newer 100 give the figure to beat. Choosing and comparing on the same games would flatter the result: in a simulation, the worst of five unchanged habits looked better the next time in 81% of tries.
- **After:** the next 60 games, wherever they are played, counted once.
- **The same yardstick:** both sides are counted again with the same version of the rules.
- **Verdict:** "rarer" if Fisher's exact test gives less than 1 in 20, otherwise "no clear change". Until 60 games it says "too early to tell". A second attempt at the same habit needs less than 1 in 100.
- **No false credit:** "rarer" says that the habit faded, not that Mateo caused it.

If a habit occurs in 40% of games and is halved, this finds it in 81% of simulated tries. At 20% of games it finds it in only 42%. So Mateo offers a habit only if it is common enough to measure. The simulation is in [power.py](../experiments/habits/power.py).

## 4. The releases

**For every release:**

- The five conditions for finishing a milestone stand ([first roadmap](chess-roadmap.md#when-its-finished)), and each release is worth installing by itself.
- Saved games, sync and the link between devices are tested against every version in the store.
- From 1.2 on, everything new is also there in Bulgarian, by VoiceOver and in the wide layout, if 1.1 shipped those pieces.
- About a quarter of the time stays free. Each window includes time for faults, App Review and what users report. Urgent faults get a small release in between, such as 1.1.1.
- The newest release on GitHub always carries the disk image, or isn't marked as the latest.

### 1.1: play a friend, on every screen, in two languages

The scope, dates and cut rules are those of the [1.1 plan](chess-version-1.1.md) (D-082). This section only breaks it into work.

- **Who gains:** two people who want a quiet game together, iPad owners, people who use VoiceOver, and Bulgarian readers.
- **In:** SharePlay, iPad, iPhone Duo, VoiceOver, Bulgarian. It also brings 1.0.1 and 1.0.2 to the App Store.
- **Out:** online play with strangers, other languages, new chess features.

| Step | Work | Target |
|---|---|---|
| 0 | The Mac download works, the tests on GitHub are reliable, test files from 1.0.0 are kept | 3 January |
| 1 | SharePlay, ending in a finished game with a second player | 17 January |
| 2 | iPad layout | 20 January |
| 3 | iPhone Duo layouts | 21 January |
| 4 | VoiceOver, tried by ear | 23 January |
| 5 | Bulgarian | 24 January |
| 6 | Everything checked, then submitted | 25 January |

- **Depends on:** a second player, Apple's review of the test build, and Apple's review of the app.
- **Risks:** the test build must be sent well before 10 January. Developers have reported waits of [several days](https://developer.apple.com/forums/thread/859817). iPad and Duo are checked only in the simulator, and support for iPad can't be withdrawn.
- **Finished when:** every piece that ships meets its step in the 1.1 plan, and a cut piece has left nothing behind.
- **The pieces don't wait for each other.** The steps are an order, not a chain: a cut piece never holds up the next.
- **If a piece is cut:** it moves to 1.2 as D-082 says and is done first there. Later windows then move by the time it takes.

### Two experiments before 1.2

They change nothing in the app. They follow once 1.1 is submitted, and end by 28 February. First a small program is built that reviews a file of games and counts their habits with the app's own rules.

| Question | How | Pass mark | If it fails |
|---|---|---|---|
| **1. Is a habit real?** | Review 200 past games of one player. Compare the older 100 with the newer 100. | At least one of the three to five habits occurs in 40% of games or more in both halves | Plan for 200 games after, if enough are played. Otherwise 1.4 shows habits without a verdict, and the promise of 2.0 is made smaller |
| **2. What do unexplained slips have in common?** | Sort 200 unexplained slips from the 120 games by hand | By that estimate, at most five new proofs would cover a third of them | 1.3 becomes smaller and takes only the proofs that are worth it |

### 1.2: your games come in

- **Who gains:** anyone who plays elsewhere and wants Mateo to know those games.
- **In:**
  - Fetch your public games from Chess.com or Lichess by username, when you press a button. No password or account. This replaces D-017.
  - Review many games in one go. It can be stopped and continued, and gives way when the iPhone gets hot.
  - Three to five broad habits over as many games as you choose, by kind of game, instead of the last 30.
- **Out:** fetching by itself, sending anything to those sites, and choosing a habit to work on.
- **Depends on:** the public services of both sites, which each answered a test request on 1 January. Experiment 1 supplies the numbers.
- **Risks:** a site can change or refuse. The PGN file stays as the other way. 200 reviews would take about 40 minutes on the Mac and heat the iPhone, by the measured 12 and 20 seconds each. Their size in iCloud hasn't been measured.
- **Needs you:** your username and your judgement of the result.
- **Finished when:** 200 games of yours are fetched, reviewed and counted on the Mac, they appear on the iPhone through iCloud, fetching again adds no game twice, and a device on 1.0.2 still reads all of them.

### 1.3: more mistakes explained

- **Who gains:** everyone who has seen a mistake marked without being told why.
- **Outcomes:**
  - New proofs are added in the order of how many slips they explain. Work stops at the first one that would explain fewer than 3 in 100 of the unexplained slips.
  - On 120 fresh games from the same public source, more blunders and mistakes have a proven reason than today's rules give there. The provisional goals are 60% of mistakes and 85% of blunders. On the first 120 games it was 46% and 74%. Experiment 2 corrects the goals before the work starts.
  - The second program refutes none of them.
- **Out:** a language model in any role, and opinions about a position that can't be proved (D-015, D-034).
- **Risk:** each proof covers less than the one before. The stopping rule limits that.
- **Needs you:** reading a sample of the new reasons.

### 1.4: one habit, from finding to checking

- **Who gains:** the player who knows what goes wrong and not what to do about it.
- **Outcomes:**
  - You choose one habit, or accept the one Mateo suggests. Only one is worked on at a time.
  - It leads to its lesson and to puzzles of its kind.
  - Progress says where you stand: "too early to tell", "rarer" or "no clear change", by the rule in section 3.
  - Learn has a lesson for each habit that can be chosen, so three to five new ones.
  - Puzzles come from your own slips, which today cover only missed wins and saves, and from matching themes in the collection.
  - Your choice, the games it is measured against and the date sync the way lesson progress does, so older versions keep them.
- **Out:** several habits at once, plans for the week, reminders, scores.
- **Depends on:** experiment 1, 1.2 and 1.3.
- **Risk:** the habit doesn't fade. That is a result, and the app says so.
- **Needs you:** reading the new lessons, and choosing your habit once 1.4 is installed. The 60 games after that belong to 2.0.

### 2.0: the coach

- **Who gains:** the same player, for every habit Mateo can name.
- **Outcomes:** the conditions in section 3 are true. The coach has one clear place in the app. Every habit that passed experiment 1 is in it.
- **Out:** everything that doesn't serve the coach.
- **Needs you:** about 60 games after choosing a habit. This takes as long as it takes.
- **Risk:** the number is used because it is time. Without condition 2, the work ships as 1.5.

1.3, 1.4 and 2.0 are split into work only when the release before them is out.

## 5. Now, next, later, not doing

**Now:** 1.1 and the two experiments.

**Next:** 1.2, and in it the open trial of a new connection with both devices off every network ([issue #1](https://github.com/BorisSavianov/mateo/issues/1)).

**Later, on the way to 2.0**

| Idea | Place |
|---|---|
| Import by username | 1.2 |
| Patterns across your games | 1.2 and 1.4 |
| Puzzles by theme | 1.4, for the chosen habit only |
| Every blunder as a puzzle (D-083) | 1.4, for the chosen habit only |
| A larger Learn | 1.4, where a habit has no lesson |
| Results by opening | 2.0 at the earliest, if the games show that openings matter |

**Later, for 3.0**

| Idea | Why it waits |
|---|---|
| Daily puzzle widget, Spotlight, Handoff | Craft. Nothing in the coach needs them |
| A frame lost on some moves as a piece slides | Measured again in 1.1. It is repaired at once if it breaks a limit |
| A list of all puzzles you've tried | The coach shows the ones that matter |
| Two players on one device | SharePlay and the link cover most of it |
| Playing on from a review, showing threats (D-083) | Good tools, but not needed for the loop |
| More languages | Bulgarian must first show what a language costs |
| Endgame tablebases | Stockfish is enough at this level |
| Scanning on the Mac, opponents below about 600 or between 1900 and Stockfish | No need has been seen |
| Takebacks and spectators over SharePlay | The plain game must prove itself first |
| A video for the App Store | It helps the listing, not the player |
| Replacing Core ML with Core AI (R-009) | Only when Apple forces it |

**Not doing**

| Idea | Reason |
|---|---|
| Online play with strangers, accounts, social features | Needs a server and moderation |
| Streaks, badges, reminders, notifications | Against calm (D-011) |
| Payments, tips, advertising, tracking | Against free and private |
| Warnings during a game, a plan button during games or puzzles | They would play for you |
| A mined collection of drills, plan statistics | The collection's puzzles and your own slips cover it |
| A language model for explanations | It can't prove what it says (D-015) |
| Opening repertoire training | You manage openings, and others do it well (D-084) |
| Board and piece themes, 3D pieces | One design, finished (D-023, D-065) |
| Chess variants, named characters, a rating from one game | Nothing has changed since the [scope](chess-feature-scope.md) |
| Reviews in the background on the iPhone | Small gain (A-028) |
| Teaching the rules to beginners | Not whom 2.0 is for (D-003) |
| Intel Macs and older systems | One version to test (D-026) |
| Mainland China | It asks for documents we don't have (D-078) |

## 6. Decision points

| When | What is decided | What gets cut first |
|---|---|---|
| 17 January 2027 | Has a whole game been played over SharePlay, including a recovered connection? | SharePlay moves to 1.2 |
| 18 to 25 January | Do the other pieces fit? | Bulgarian, then Duo, then iPad. VoiceOver stays (D-082) |
| 28 February | Did the two experiments pass? | The verdict in 1.4 if no habit is common enough, parts of 1.3 if the proofs are too thin |
| Mid-April | Did 1.2 take longer than its window? | Fetching from the second site |
| Early June | Did the new reasons reach their goal, and did Apple announce something that changes the plan? | Proofs beyond the stopping rule |
| End of September | Is 1.4 out with every habit's lesson? | Habits without a lesson |
| 31 March 2028 | If 2.0 hasn't met its conditions, is the promise wrong or only late? | The promise is made smaller, not the conditions |

A decision that changes this roadmap goes into the decision log.
