# Milestone 6: iCloud. Progress

**Goal:** both devices show the same games, and no move ever disappears.

**Spec:** [roadmap](chess-roadmap.md#milestone-6-icloud), [data reference](chess-data-reference.md) sections 2 to 10 and 18, [data design](chess-data-design.md), [milestone 2's iCloud results](chess-milestone-2.md#results).

**Status: the merging rules and the sync are built and tested against a pretend iCloud. The app uses them, and the test version has a switch for them, off at first. Nothing has run against the real iCloud.** The milestone isn't finished.

## Built

All of it is in `Storage`.

| File | What it does |
|---|---|
| `Merge.swift` | Joins two versions of a game, a practice day or the settings, as section 8 says |
| `CloudStore.swift` | What waits to be sent, taking in received records, second versions, emptying after thirty days, records that only a newer version can read |
| `CloudService.swift` | The small part of iCloud that sync uses, as a protocol |
| `AppleCloud.swift` | That protocol on CKSyncEngine and the private database. It decides nothing. |
| `Syncer.swift` | When to send and ask, the switch, the account, the zone, and every answer in section 7 |
| `SyncModel.swift` | What the screens say and ask |

Changes elsewhere: `GameDatabase` lets the other files use its transactions, can run in memory for the tests, and brings a deleted game back if you play on in it. `GameRecord` accepts an emptied game.

## Tested

With a pretend iCloud that refuses a save made from an old version, as Apple's does.

| What | How | Result |
|---|---|---|
| The test values of section 19 | JSON text, fingerprints, `seen`, the second version's ID | All match |
| Random histories of 60 steps, with two and with three devices | 300 of each so far. The run of 18,000 of each is not finished. | No difference, nothing lost |
| Whether the histories notice mistakes | Six rules deliberately broken, 150 histories of each kind | Four caught. The other two go wrong too rarely for so few, and their own tests catch them. |
| An older and a newer version side by side | Half the histories run one device that reads only format 1, updated partway through or at the end | Part of the figures above |
| Full storage, another account, signed out, data deleted, batch too large, lost answer, failed save | One test each | Pass |

The histories differ from the throwaway ones of Phase 5 in three ways. A key added by a later version is only checked to survive, not merged entry by entry. "Upload again" is chosen on a device as soon as the pretend iCloud has been emptied, whether or not the app had noticed. And the numbers come from another generator, so no seed means the same history.

## How it's connected to the app

Points 1 to 8 are done, except that the released version still has no iCloud. Point 9 waits for milestone 11, and point 10 for the review screens.

1. Make a `SyncModel` only in a build with iCloud, from the Info keys `MateoAccount` and `MateoICloudContainer`:
   `SyncModel(syncer: Syncer(database: database, service: AppleCloud(container: name)), database: database, otherDevice: "iPhone")`
2. Call `opened()` when the app appears and `left()` when it goes, after the game has been saved. `left()` asks iOS for the time to send.
3. Call `registerForRemoteNotifications()`. The `Mateo` target needs the iCloud entitlements, the two Info keys and the `remote-notification` background mode, which only `MateoTest` has now.
4. When `savePlay` throws `outdated`, call `keepPlaying`. It returns the game the move went into: the same one, or the second version. Without this, a move made just after the other device's arrived isn't saved. It also brings back a game that was deleted or emptied on the other device while it was on the board.
5. Tell `SyncModel.follow` which game is on the board. Read the board again when `arrivals` goes up or `openGame` changes.
6. Read the settings and the lists again when `arrivals` goes up.
7. In a build without iCloud, call `GameDatabase.empty(cloudOff: true)` when the app starts and once a day.
8. After a damaged file is replaced, the new database fetches everything by itself. After `useLastCopy`, also call `getEverythingAgain()`, because the copy has an old bookmark.
9. When milestone 11 is connected: section 11, rule 18 (don't send the open game while the devices are linked) isn't built.
10. When milestone 7 is connected: a review that saves as it goes should be sent only when it ends or you leave it (section 9). Sync doesn't tell a running review from any other change.
11. Records are written in `store` in `CloudStore.swift`, both your own practice entries and received ones. A list worked out from day records belongs there, and in `rebuildLists`.

## Choices made while building

The documents leave these open. They stand unless you object.

- **The same moves with and without a file's comments:** the comments stay, also if the version without them was saved later.
- **Two saves with the same stamp** are ordered by their text, so that both devices choose alike.
- **A record that this app can't read,** ours or iCloud's, is never written over and never sent.
- **A held record that is read after an update** stays marked as unsent if it was, because iCloud may have lost it meanwhile.
- **An emptied record from iCloud doesn't replace a game that was brought back after that deletion.** Only an outdated copy could ask for that.
- **Playing on in a game that was deleted on the other device brings it back,** as merging the two would.
- **After signing out, the next sign-in reads all of iCloud again.** It costs one download and needs no trust in an old bookmark.
- **A failed send is tried again** at the next half-minute question, and "Not syncing" appears once failures have lasted a day. A full iCloud is tried again only at the next start or with "Try Again". The same goes for a record that's refused as too large even on its own.
- **No network shows no line,** also when iCloud can't say which account is signed in because of it.
- **A zone that was read once counts as seen,** also if it was empty. If it goes missing later, the app asks before making it again.
- **Practice days are merged and synced,** but the `entry` table and `own` puzzles are left for milestones 7 and 9.
- **The wording for the states the documents don't name** is in `SyncModel`: for example "Not syncing. You're signed out of iCloud."

**Chosen when it was connected to the app:**

- **The line about sync stands at the bottom of the Mac's sidebar** and opens Settings.
- **"Continued on your iPhone" or "on your Mac"** stands in your tray until your next move.
- **If both devices played on,** the board stays with your own moves, as a second version of the game.

## Not done yet

- **Nothing on real devices:** `AppleCloud` compiles and its error mapping is tested, but CKSyncEngine has never run it.
- **The released version has no iCloud yet.** Only the test version does, and there it's off until you switch it on.
- **The 100 changes, the flight-mode check and the time iCloud takes** need both devices.
- **Unknown until tried:**
  - what a device is told if the data was deleted and already uploaded again before it noticed. If it isn't told, it keeps everything but doesn't upload what only it has.
  - whether iCloud tells which account is signed in without a network
  - which answer a batch that's too large gives through CKSyncEngine
  - whether CKSyncEngine keeps a refused record on its own list
  - whether the background time on the iPhone is enough (A-028)
