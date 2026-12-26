# Milestone 2: the three uncertain parts. Implementation plan

**Goal:** a measured answer to three questions: do the iPhone and Mac connect directly without a Wi-Fi network, does iCloud carry records between them (how fast, and announced or not), and does the iPhone get Stockfish's memory back.

**Spec:** [roadmap](chess-roadmap.md#milestone-2-the-three-uncertain-parts), [architecture](chess-architecture.md), [data reference](chess-data-reference.md), [performance](chess-performance.md). Built by Claude in one session, without helpers.

## Global constraints

- Branch `milestone-2`. No merge and no tag before the milestone is accepted.
- Ask first: the iCloud container (name shown), making the layout permanent, any download, any helper.
- Test first. Apart from the app, a module may use only ChessCore and Apple's frameworks.
- Only `MateoTest` gets the new parts. `Mateo` stays as it was.
- The test screen is not part of the finished app.
- The container name and team stay in `Config/Local.xcconfig`.

## Tasks

1. **Engines:** Stockfish 19 built from `Vendor/` in the package, with the four safety rules and the memory remedy. Stockfish's source stays unchanged.
2. **DeviceLink:** one P-256 key for each device, TLS 1.3 with both keys pinned, public keys through iCloud Keychain, length-prefixed messages, a sign of life every 2 s and lost after 6 s.
3. **Storage:** CKSyncEngine with one record type `Item`, fields `v` and encrypted `body`, in the zone `trial`.
4. **Switch:** `MATEO_ACCOUNT` in `Local.xcconfig`: `none` (default), `team` or `icloud`.
5. **Test screen** in `MateoTest`: the board follows the other device over the link or through iCloud, runs by itself and writes a log.
6. **Measure** on both devices, then record answers, limits and decisions.

## Review focus

1. A device with an unknown key, or none, gets nothing through, in both directions.
2. A lost connection is noticed within 6 s and repaired without a lost or doubled move.
3. A build without an account never opens CloudKit and still passes every test.
4. A missing, shortened or altered network file is refused without closing the app.
5. Closing Stockfish while it searches waits for the search and frees everything.

## Results

Measured on 26 December 2026 with a MacBook Air (M4) and an iPhone 16, Release builds. **The milestone is not finished:** iCloud's permanent area has not been tried, and the link without a network waits for the check by hand.

### Question 1: a direct link without a Wi-Fi network

Not answered yet. What is measured, with both devices on the same Wi-Fi network:

| What | Result |
|---|---|
| Mac's key to the iPhone through iCloud Keychain | within seconds |
| iPhone's key to the Mac, first upload | had not arrived after 20 minutes |
| The same key uploaded again, then three new keys | arrived after 4, 3, 23 and 29 s |
| Connecting | the Mac found in 14 ms, connected 0.22 s after the attempt began |
| 200 moves, run twice | no move lost or doubled |
| There and back | median 20 ms (iPhone) and 31 ms (Mac), longest 194 ms. First run: 20 and 54 ms, longest 313 ms |
| Unknown key | refused, in the tests and on the devices (while the Mac still lacked the iPhone's key) |

Trying the direct radio path by keeping the iPhone off the Wi-Fi network while both stayed on it did not work: the Mac is then only ever seen on that network. That attempt says nothing either way and was removed.

### Question 2: iCloud

Measured in the development area only. The permanent area is not tried yet.

**It carries records both ways.** In one run, with the link making 200 moves at the same time, 99 changes were saved on each device and all arrived, none lost. The iPhone asked iCloud after 10 s of quiet, and so did the Mac.

| | To the iPhone | To the Mac |
|---|---|---|
| Announced by iCloud | 94 of 98, median 2.2 s, longest 3.8 s | 2 of 99, 2.5 s |
| Brought by the app's own asking | 4 | 97, median 11.5 s |
| Longest wait | 3.8 s | 92 s, the last one, after the run had stopped asking |
| Saving to iCloud | median 1.2 s | median 1.3 s |

- **The Mac was rarely told.** The missing announcements did not reach the Mac at all. The iPhone got 99 announcements for the 99 changes, so it is not a general limit. Its four in the second row were asked for before the announcement was acted on. The cause is unknown.
- **Apple's engine does not fetch on demand.** Told to fetch without an announcement, it did not contact iCloud. The app therefore reads iCloud's database itself, with a bookmark of its own, and that brought every change.
- **The first start after making the container stalled.** For about 100 s the engine reported the container and the account as not ready. It did not happen again.

### Question 3: Stockfish's memory

Yes, the iPhone gets it back with the remedy. Ten times open and closed, four searches, memory of the app in MB:

| | Before | Open | Closed, rounds 3 to 10 |
|---|---|---|---|
| iPhone, with the remedy | 58 | 445 to 458 | 153 |
| iPhone, without | 55 | 440 to 453 | 314 (once 204) |
| Mac, with the remedy | 84 | 482 to 503 | 190 to 211 |

After the first round the iPhone was at 45 MB, after the second at 155 MB, and it did not grow after that. The target after leaving the app is 200 MB and the limit 250 MB.

### Known limits

- About 100 MB stays on the iPhone from the second round on. It seems to be memory Apple's allocator keeps to use again; asking it to give the memory up changed nothing.
- An iPhone that the Mac refuses tries again about once a second, without waiting longer each time.
- Apple's contrast check faults "Turn board" in Dark in some runs on the iPhone 17 simulator. It does the same on `main`.
- The tests and the test version need `Scripts/fetch-dependencies.sh` first.
- The trial records are still in iCloud's development area.
