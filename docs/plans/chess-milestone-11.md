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
4. The Mac can lose a move to a power cut in a game that isn't the latest. When the iPhone sees a shorter game come back, it sends `mine` a second time and the Mac takes the longer log.
5. The `data` of pairing step 4 is the word "confirmed", written as hex like the other steps.
6. The second key upload happens once for each search: take back, wait 30 s, publish.
7. Keys paired with a code are kept on this device only.
8. A move the iPhone made and the Mac didn't take can leave a game without any move. The iPhone then removes it from its database.

## Test results

Measured on a MacBook Air (M4), Release builds, without real devices.

**Simulation.** The real `LinkMachine` runs on both sides, over a connection that delays messages by 2 to 300 ms, repeats 1.5% of them, silently drops 0.3% of moves and confirmations, breaks, and delivers late messages of old connections. People lock their phones, take calls, restart, sometimes with a power cut, and do everything the game offers.

10,000 evenings with the final check: 31,275 games, 443,137 events, 139,863 broken connections, 39,878 locks, 40,153 restarts (12,000 with a power cut). No game ended with different positions or clocks, and no move or resignation was lost or doubled.

**200,000 evenings: not yet clean.** The run made before the last corrections to the check failed in 86 evenings. In 64 of them the check's limit on a clock running after a break was too tight; the corrected limit was tried on seeds 10,000 to 39,999, where every such failure went. Of the other 22, replayed with the final check, 14 were faults of the check and **8 still fail**. The full 200,000 haven't been run again.

| Seeds | What fails | What is known |
|---|---|---|
| 74176, 91556, 148228 | A resignation is lost | The iPhone resigns before the first move. In 74176 the link was already broken without either knowing: nothing keeps a game without a move, so it goes on. The other two look alike and weren't traced |
| 90960, 166937 | A resignation is lost, mid-game | Not explained. May be a real fault |
| 28161 | A move is lost | A `game` message sent before the Mac had the iPhone's first move made the iPhone drop it; the player moved again, and the first move counted |
| 191143 | A move is lost | Not looked at |
| 75762 | A clock lost 76 ms less than was used | Not looked at |

Replay them with `MATEO_LINK_SEEDS=28161,75762,...` and `--filter noGameEndsWithDifferent`; `MATEO_LINK_SEED` prints the whole evening. A long run goes in parts with `MATEO_LINK_FROM`.

The check excuses these, which follow from the faults themselves:

- moves that only a device which then lost power ever had;
- an older game the Mac lost moves of to a power cut, until it's opened again;
- what hung on a message the simulation dropped without breaking the connection;
- an event that power cuts took from both devices;
- the one-move game described under "Known limits".

**The check itself.** Three versions broken on purpose are each caught: messages of games lost, an iPhone that saves nothing, and old connections that still count.

**Versions.** Apps with no common version never open a game. A newer app that still speaks ours plays like any other.

**Real connection.** Over TLS on this Mac's loopback: a game across two connections, a wrong key refused, pairing with a code, and nothing but `pair` getting through an unknown key.

**Module tests.** All pass. One speed test (`takesWellUnderATenthOfASecond`, not part of this work) fails at background priority on a busy Mac and passes at normal priority.

**Apps.** `Mateo` and `MateoTest` build for the Mac and for the iOS simulator (`ARCHS=arm64`), unsigned. The app tests weren't run.

## Known limits

- If the Mac resigns before the first move while the iPhone moves, and the iPhone then loses power, the iPhone can keep a one-move game that the Mac doesn't have. Nothing is lost: the move came after the end.
- A game the Mac lost moves of, and that isn't opened again over the link, is repaired only by iCloud.
- Rule 18, holding back the iPhone's upload until the connection or the game ends, belongs to milestone 6.
- The app's code in `LinkPlay` and the Keychain item for paired keys have no tests: both need the real Keychain or two devices.
- A game that arrives through iCloud while the app runs must be passed to `LinkedSession.know`.

## Not done

- Limits for finding, connecting again and answering
- The hour in which the devices play each other on battery power without a Wi-Fi network
- Your game with a lock, a call and another room
