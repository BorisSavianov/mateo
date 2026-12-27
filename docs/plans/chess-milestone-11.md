# Milestone 11: Mac against iPhone

**Status:** built with its screens and tested without real devices. **The milestone isn't finished.** Nothing has run between the two devices, and the roadmap's items listed under "Not done" remain. Only the test version offers it.

**Spec:** [roadmap](chess-roadmap.md#milestone-11-mac-against-iphone), [data reference](chess-data-reference.md) sections 3, 11, 12 and 19, [architecture](chess-architecture.md), D-055 and D-057.

## What there is

| Where | What |
|---|---|
| `GameSession/LinkMessage` | Every message of section 11, its size limit, the versions |
| `GameSession/LinkGame` | A game between the devices, read from and written as its record |
| `GameSession/LinkMachine` | Both sides as a plain value: what arrives and what the player does go in, what to save and send comes out |
| `GameSession/LinkedSession` | The same for the screens, with `LinkChannel` and `LinkStore` for what it needs from outside |
| `DeviceLink/Pairing` | The six-digit code |
| `DeviceLink/KeyUpload` | The second upload after a minute (D-057) |
| `DeviceLink` connection | The other device's key, and a connection that carries only `pair` while pairing is open |
| `Storage/GameDatabase+Link` | Saving the official game, removing a game without a move, the open game |
| `App/Model/LinkPlay` | Joins the three |
| `App/Model/LinkModel`, `App/Screens/LinkScreen` | The screens: finding the other device, pairing, inviting, the board, a lost link |
| `App/Testing/PretendLink` | A second device inside the app, for tests and pictures |

A module may use only ChessCore, so `GameSession` states what it needs as two protocols and the app provides them.

## What the screens need

The app makes one `LinkedSession` and one `LinkCarrier` for it (`App/Model/LinkPlay.swift`). Both are on the main actor and observable.

- **Setting up:** `try await LinkedSession.open(database)`, then `LinkCarrier(session:)`.
- **Finding:** call `start()` when the app comes to the front. The Mac calls and the iPhone announces itself; there is no separate "looking" state, only `session.isConnected` being false. `hasNoKeys` means this build has no Keychain.
- **Pairing:** `pair()` on both devices, show `code`, then `confirmCode()` or `denyCode()`; `pairingFailed` says it didn't work.
- **Starting:** `invite(side:control:start:)`, `resume(id)` for an unfinished game, `withdraw()`, `isInviting`; on the other side `invitation` (its `side` is the inviter's; `resumes` is a game's ID), `accept()`, `decline()`.
- **Playing:** `state`, `clocks`, `human`, `isYourTurn`, `isLive`, `isClockRunning`, `play(_:)`, `resign()`, `offerDraw()`, `acceptDraw()`, `declineDraw()`, `drawOffered`, `drawPending`, `isUnsaved`, `onChange`.
- **A lost link:** `isConnected` and `isLive` turn false, the running clock stops, and an open invitation or draw offer lapses. `updateNeeded?.updateText` is the sentence about an old app.
- **Going on:** nothing to do: the carrier keeps calling and the two compare the game when they meet. `finishLater()` closes the game until one of you calls `resume`.
- **Leaving:** `stop()` when the app leaves the front or the iPhone locks.

The app does the rest: the clocks, no "Resign" before the first move, a screen that stays on, going on only by invitation, and words for a refused local network. The released version still lacks the two local network keys of `Info-Test.plist` and the network entitlements. They're added once a game has been played between your devices.

## Screens

- **"Play someone on your Mac"** stands on Play, and "on your iPhone" on the Mac. The first time, it explains itself, and only then does the app look for the other device or ask for the local network.
- **An invitation appears on Play,** with the side and the time, and with Accept and Not now.
- **During a game** you can offer a draw, resign or finish later. There are no takebacks and no hints.
- **A lost link** dims the board and stops the clocks. The game goes on by itself once the other device is back.
- **Leaving the screen** finishes an open game later and takes back an invitation.
- **Tests:** eight app tests and six screen tests with the pretend second device, in light, dark and the largest text. Both sides run the real `LinkedSession`, but not the real connection.

## Choices where the documents were unclear

1. `side` in `invite` is the inviter's.
2. `inv` and `offer` are random whole numbers.
3. A first move can cross "Finish later". A game without a move is therefore kept in memory until the app closes, and becomes the latest game again if its first move arrives.
4. The Mac can lose a move or a resignation to a power cut in a game that isn't the latest. When the iPhone sees the game come back without it, it sends `mine` a second time, and the Mac takes the longer log, or adds the resignation also after another move.
5. The `data` of pairing step 4 is the word "confirmed", written as hex like the other steps.
6. The second key upload happens once for each search: take back, wait 30 s, publish.
7. Keys paired with a code are kept on this device only.
8. A move the iPhone made and the Mac didn't take can leave a game without any move. The iPhone then removes it from its database.
9. Resigning before the first move also counts the game as left, so that it stays closed if the resignation never arrives and the device that made it has restarted.
10. A `game` that lacks only events still on their way doesn't remove them, and one with nothing new doesn't interrupt a running clock.

**On the screens:**

- **Only the test version offers it** until you've played a game between your real devices.
- **The app looks for the other device only after you ask,** once on each device.
- **An accepted game opens over anything else.** What was open is kept for later.
- **"Continue" on such a game sends an invitation** to go on.
- **iCloud gets the game only after the link or the game has ended.**

## Test results

Measured on a MacBook Air (M4), Release builds, without real devices.

**Simulation.** The real `LinkMachine` runs on both sides, over a connection that delays messages by 2 to 300 ms, repeats 1.5% of them, silently drops 0.3% of moves and confirmations, breaks, and delivers late messages of old connections. People lock their phones, take calls, restart, sometimes with a power cut, and do everything the game offers.

**200,000 evenings (seeds 0 to 199,999): no game ended with different positions or clocks, and no move or resignation was lost or doubled.** The long run uses the same source files in a small separate program, which is faster than the test package. The 10,000 evenings of the test run hold 31,275 games, 443,137 events, 139,863 broken connections, 39,878 locks and 40,153 restarts (12,000 with a power cut).

An earlier long run didn't come out clean. Besides faults of the check itself, it found four in the game, each now covered by a test:

- a resignation the Mac lost to a power cut stayed lost once the Mac's player had moved;
- a `game` message could drop a move still on its way;
- a `game` message with nothing new could give back, or take early, part of a turn;
- a resignation before the first move was undone if the news was lost and the app restarted.

The second and third need a message that arrives twice or out of step. The simulation repeats messages within a connection, which TLS over TCP doesn't.

`MATEO_LINK_SEED` prints a whole evening, `MATEO_LINK_SEEDS=1,2,3` says what failed in some of them, and a long run goes in parts with `MATEO_LINK_EVENINGS` and `MATEO_LINK_FROM`.

The check excuses these, which follow from the faults themselves:

- moves that only a device which then lost power ever had;
- an older game the Mac lost moves of to a power cut, until it's opened again;
- what hung on a message the simulation dropped without breaking the connection;
- an event that power cuts took from both devices;
- a resignation in a game that never got a move and is closed on both devices;
- a move made while the other player's ending was on its way, when the Mac then lost that ending to a power cut;
- the one-move game described under "Known limits".

**The check itself.** Three versions broken on purpose are each caught: messages of games lost, an iPhone that saves nothing, and old connections that still count.

**Versions.** Apps with no common version never open a game. A newer app that still speaks ours plays like any other.

**Real connection.** Over TLS on this Mac's loopback: a game across two connections, a wrong key refused, pairing with a code, and nothing but `pair` getting through an unknown key.

**Module tests.** All 477 pass. One speed test (`takesWellUnderATenthOfASecond`, not part of this work) has failed at background priority on a busy Mac.

**Apps.** `Mateo` and `MateoTest` built for the Mac and for the iOS simulator (`ARCHS=arm64`), unsigned.

## Known limits

- If the Mac resigns before the first move while the iPhone moves, and the iPhone then loses power, the iPhone can keep a one-move game that the Mac doesn't have. Nothing is lost: the move came after the end.
- If the Mac moves first, the iPhone resigns before it sees that move, the resignation is lost and the iPhone restarts, the game is left unfinished instead of resigned.
- A game the Mac lost moves of, and that isn't opened again over the link, is repaired only by iCloud.
- The app's code in `LinkPlay` and the Keychain item for paired keys have no tests: both need the real Keychain or two devices.
- A game that arrives through iCloud while the app runs must be passed to `LinkedSession.know`.

## Not done

- Limits for finding, connecting again and answering
- The hour in which the devices play each other on battery power without a Wi-Fi network
- Your game with a lock, a call and another room
