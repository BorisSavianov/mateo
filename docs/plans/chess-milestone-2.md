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

Measured on 26 December 2026 with a MacBook Air (M4) and an iPhone 16, Release builds. **The milestone is not finished:** iCloud has not been measured, and the link without a network waits for the check by hand.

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

Not measured. The layer and its record are built and tested without iCloud. The container does not exist yet.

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
