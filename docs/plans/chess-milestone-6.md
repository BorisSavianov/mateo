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
| Random histories of 60 steps, with two and with three devices | 18,000 of each, with 1,058,000 changes and 77,000 deletions | No difference between the devices, nothing lost. Nine odd cases are explained below. |
| Whether the histories notice mistakes | Six rules deliberately broken, 150 histories of each kind | Four caught. The other two go wrong too rarely for so few, and their own tests catch them. |
| An older and a newer version side by side | Half the histories run one device that reads only format 1, updated partway through or at the end | Part of the figures above |
| Full storage, another account, signed out, data deleted, batch too large, lost answer, failed save | One test each | Pass |

The first run of all 36,000 reported nine. In none was a move, a note or a result lost:

- **Three "forgotten deletions" were a fault of the test.** It changed a key of a later version twice, and only that version would know how to merge the two.
- **Four needless copies and one missing hint mark** follow from the rules, which merge each game on its own. If a deleted game was emptied before work on it arrived from another device, the emptied one can't say any more what it held. If iCloud was emptied and filled again, a game can come back beside a version that has the same moves. You'd see one game too many in the list, and can delete it.
- **One deleted game was never emptied** within the six weeks. It was deleted while the clock was 400 days ahead, and the clock was put right later. It stays in Recently Deleted until the clock is there again. Correcting that date could empty another game too early, so it's left.

The check now passes over exactly these cases. All nine histories pass, and two rules broken on purpose are still caught.

The histories differ from the throwaway ones of Phase 5 in three ways. A key added by a later version is set once and only has to survive, not merged entry by entry. "Upload again" is chosen on a device as soon as the pretend iCloud has been emptied, whether or not the app had noticed. And the numbers come from another generator, so no seed means the same history.

## How it's connected to the app

All points are done, except that the released version still has no iCloud.

1. Make a `SyncModel` only in a build with iCloud, from the Info keys `MateoAccount` and `MateoICloudContainer`:
   `SyncModel(syncer: Syncer(database: database, service: AppleCloud(container: name)), database: database, otherDevice: "iPhone")`
2. Call `opened()` when the app appears and `left()` when it goes, after the game has been saved. `left()` asks iOS for the time to send.
3. Call `registerForRemoteNotifications()`. The `Mateo` target has the same Info keys and background mode as `MateoTest`, and gets the iCloud entitlements from the setting in D-063.
4. When `savePlay` throws `outdated`, call `keepPlaying`. It returns the game the move went into: the same one, or the second version. Without this, a move made just after the other device's arrived isn't saved. It also brings back a game that was deleted or emptied on the other device while it was on the board.
5. Tell `SyncModel.follow` which game is on the board. Read the board again when `arrivals` goes up or `openGame` changes.
6. Read the settings and the lists again when `arrivals` goes up.
7. In a build without iCloud, call `GameDatabase.empty(cloudOff: true)` when the app starts and once a day.
8. After a damaged file is replaced, the new database fetches everything by itself. After `useLastCopy`, also call `getEverythingAgain()`, because the copy has an old bookmark.
9. While the devices play over their own connection, `SyncModel.hold` keeps that game back (section 11, rule 18).
10. It also keeps a game back while its review is running, until it ends or you leave it (section 9).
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
- **The real app has no iCloud yet.** It's prepared behind one setting (D-063). The test version has it, off until you switch it on.
- **The 100 changes, the flight-mode check and the time iCloud takes** need both devices.
- **Unknown until tried:**
  - what a device is told if the data was deleted and already uploaded again before it noticed. If it isn't told, it keeps everything but doesn't upload what only it has.
  - whether iCloud tells which account is signed in without a network
  - which answer a batch that's too large gives through CKSyncEngine
  - whether CKSyncEngine keeps a refused record on its own list
  - whether the background time on the iPhone is enough (A-028)
