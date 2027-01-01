# Mateo 1.1: plan

Status: **approved by you on 2026-12-31** (D-082). Nothing is built until you ask.

IDs such as D-055 refer to the [decision log](chess-decision-log.md).

## Aim

Ship the five things the featuring nomination promises, released between **1 and 14 February 2027**:

1. Play a friend over FaceTime (SharePlay)
2. A real iPad layout
3. Layouts for iPhone Duo
4. VoiceOver for games, puzzles and review
5. The app in Bulgarian

**Not goals:** online play with strangers, accounts, other languages, a Bulgarian store page (App Store Connect offers none), new chess features.

**What would make 1.1 a failure:** a half-working piece in the release, a lost or damaged saved game, a game between your Mac and iPhone that stops working, or a Bulgarian app with English left in it.

## Order and dates

| Step | What | Done by | Real hardware | Second person |
|---|---|---|---|---|
| 0 | Safety net | 3 January | No | No |
| 1 | SharePlay | 17 January | Two devices on different Apple Accounts | **Yes**, a friend on iOS 27 or macOS 27 |
| 2 | iPad | 20 January | Wanted, but there is none: simulator only | No |
| 3 | iPhone Duo | 21 January | Wanted, but there is none: simulator only | No |
| 4 | VoiceOver | 23 January | Your iPhone and Mac | No |
| 5 | Bulgarian | 24 January | Your iPhone and Mac | You, to check the words |
| 6 | Submit | 25 January | Your iPhone and Mac | No |

The dates are limits to steer by, not estimates. Submitting on 25 January leaves room for one rejection. You choose the release day in App Store Connect.

SharePlay goes first because it depends on someone else and on Apple's review of a TestFlight build. VoiceOver follows the new layouts, which change what is read and in which order. Bulgarian is last, when the wording has stopped changing.

## If time runs short

The date stays and a piece moves to 1.2 (your choice).

1. **17 January, SharePlay:** you and your friend have finished a game, including one lost connection that recovered. If not, SharePlay moves to 1.2.
2. **After that,** cut in this order: Bulgarian, then iPhone Duo, then iPad. Cutting Duo saves the least, since it mostly reuses the iPad's layout.
3. **VoiceOver is not cut.** It is the smallest piece, and most of it exists since 1.0.

Each piece is built on its own branch and joins `main` only when it is done, so a cut leaves nothing behind. For each cut, you edit the nomination in App Store Connect.

## Step 0: safety net

- Keep a database, a set of records and a recorded game between devices from 1.0.0 as test files. The data design asks for this and none exist yet.
- Raise the version to 1.1.0.
- From here on, new wording is written as whole sentences, never glued from fragments, so that step 5 doesn't have to undo it.

## Step 1: SharePlay

**What you get:** during a FaceTime call, or by starting one from Mateo, two people play. Either side, any time control, draw offers and resigning. No takebacks, hints or spectators. The finished game is in Games on both sides and can be reviewed. iPhone, iPad and Mac can all play each other. In the app it starts from Play.

**How:** the tested link between your devices carries it.

- The roles "Mac" and "iPhone" become **host** and **guest**. The host keeps the official game.
- A new connection sends the same messages over SharePlay. Apple's documentation doesn't promise that they arrive in order, so it numbers them and sorts them.
- What the Mac and iPhone send each other doesn't change, so 1.0 and 1.1 can still play each other.
- A friend's game is a new kind of record. A 1.0 app on another of your devices must show it or hold it back, never damage it. The test files of step 0 check this.

**Choices I made, open to objection:**

- The opponent is called "Your friend", because SharePlay tells an app no names.
- If the call ends mid-game, the game is kept as it stands, without a result, and can't be continued.
- A third person in the call is told that the game is full.

**Needs from you:**

- A yes to switching on Group Activities for the app's identifiers in your developer account.
- A yes to TestFlight, and your friend's invitation. The first build for someone outside your team waits for Apple's beta review.
- A few calls with your friend between about 10 and 17 January.
- Before installing a beta, export your games as PGN. TestFlight builds use your real iCloud.

**Tests:** lost, late and reordered messages in simulated games. A real call needs the two devices, because the simulator has no FaceTime.

**Not verified:** whether the direct download for the Mac (D-076) may use SharePlay. Apple's capability table doesn't list it. It is tried first. If it fails, the disk image goes without SharePlay, as it goes without Game Center (D-077).

## Step 2: iPad

**Today:** Mateo is an iPhone app, so an iPad shows it in a small window.

- On a narrow window it looks like the iPhone. On a wide one, the board stands beside its column, as on the Mac.
- All orientations and any window size, on every screen: Play, a game, puzzles, Games, review, analysis, progress, settings, the chess clock and scanning.
- Wording that says "iPhone" is corrected.
- In the game between your devices, an iPad takes the iPhone's place beside the Mac. An iPad and an iPhone don't connect to each other that way.
- The App Store needs iPad screenshots.

**Once an update supports iPad, a later one can't drop it.**

**Unverified without an iPad:** how touch feels, the engines' speed and memory, and scanning with its camera. App Review will run it on a real one.

## Step 3: iPhone Duo

- Closed, it stays as in 1.0, where the app's screen tests pass.
- Open, it takes the wide layout where that fits better.
- Folding or opening during a game, puzzle or review keeps the position, the selection and any open sheet.

**Unverified without a Duo:** the real hinge. Duo screenshots are optional until April 2027.

## Step 4: VoiceOver

**Already there:** every square is read, moves are announced, there are lists of legal moves and captures, the advantage graph plays as sound, and an automatic check runs on the screens. **Nobody has tried it by ear.**

- I write a short script for each: a game, ten puzzles, and a review with its key moments.
- You run them with VoiceOver on your iPhone and Mac, with the screen curtain on for the iPhone.
- I fix what you find, with a test for each fault where a test can see it.
- Done when you can finish all three without looking.

## Step 5: Bulgarian

This is more than translating.

- **Collect the wording.** The app has no string catalogue yet, and the one in `BoardUI` is empty.
- **Rewrite the review's sentences.** They are built from English fragments. Bulgarian needs whole sentences for each piece, because of gender and the definite article.
- **Moves on screen and spoken:** Ц, Д, Т, О and К, no letter for pawns, `x` for a capture, `0-0` and `0-0-0`, `+` and `#`. This follows appendix C of the [FIDE Laws of Chess](https://handbook.fide.com/chapter/E012023), which lets each language use its own letters, with the letters of [Bulgarian usage](https://bg.wikipedia.org/wiki/%D0%A8%D0%B0%D1%85%D0%BC%D0%B0%D1%82%D0%BD%D0%B0_%D0%BD%D0%BE%D1%82%D0%B0%D1%86%D0%B8%D1%8F). Bulgarian writing often uses `:` for a capture; I chose FIDE's `x`.
- **Stays English:** PGN and FEN, opening names, licence texts and the name Mateo.
- **Typing moves on the Mac** also accepts the Bulgarian piece letters.
- **Also translated:** the camera and local network questions, and puzzle themes.
- **Language:** the app follows the device's language, or the one you set for Mateo in its settings on the device.
- **Check:** every screen with the longer words and at large text sizes, and VoiceOver speaking Bulgarian. The display type has all the Cyrillic letters.
- **Your part:** you read every string beside its English, then walk through the app in Bulgarian.

## Step 6: release

- All tests, and the performance limits on your iPhone and Mac.
- One upgrade from 1.0.0 with your own data.
- Text for "What's new" in keeping with "chess that says it out loud", new screenshots, and a sentence on SharePlay in the privacy text if it needs one.
- The App Store builds and the disk image. Nothing is submitted without your yes.

## Approaches considered

**Order**

- **Risk first (chosen):** SharePlay, iPad, Duo, VoiceOver, Bulgarian. The piece that depends on others has the most time.
- **Safe first:** VoiceOver, iPad, Duo, Bulgarian, SharePlay. Four pieces are secure early, but your friend would test in the last week.

**SharePlay**

- **Reuse the device link (chosen):** its clocks, draws, resigning and reconnecting are tested. It changes shipped code.
- **A separate protocol:** the shipped link stays untouched, but those rules would exist twice.

## Left to the building

Which player hosts, how the wide screens are navigated, and the exact arrangement of each screen. These are settled in each step's detailed plan, within what's written here.

## Next

Each step gets its own detailed plan when you ask me to build it.
