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

Measured on 26 and 27 December 2026 with a MacBook Air (M4) and an iPhone 16, Release builds. **The milestone is finished** (D-058). A connection made while both devices are already off every network is untested (issue #1).

### Question 1: a direct link without a Wi-Fi network

**Yes, if the Mac calls the iPhone.** The other way round, as the architecture had it, failed every time.

With both devices on the same Wi-Fi network, the iPhone calling the Mac:

| What | Result |
|---|---|
| Mac's key to the iPhone through iCloud Keychain | within seconds |
| iPhone's key to the Mac, first upload | had not arrived after 20 minutes |
| The same key uploaded again, then three new keys | arrived after 4, 3, 23 and 29 s |
| Connecting | the Mac found in 14 ms, connected 0.22 s after the attempt began |
| 200 moves, run twice | no move lost or doubled |
| There and back | median 20 ms (iPhone) and 31 ms (Mac), longest 194 ms. First run: 20 and 54 ms, longest 313 ms |
| Unknown key | refused, in the tests and on the devices (while the Mac still lacked the iPhone's key) |

**The iPhone calling the Mac, without a network:** the iPhone saw the Mac's announcement over the direct radio, asked for its address and never got an answer. Each attempt was given up after 20 s. Nothing reached the Mac, and it made no difference whether the Mac was on a network. The cause is not known.

**The Mac calling the iPhone:** it connected over the direct radio in under a second.

| The Mac calling | iPhone off every network, Mac on Wi-Fi | Both off every network |
|---|---|---|
| Moves each way | 225 | 135, in about 90 s |
| There and back, median | 19 ms (iPhone), 26 ms (Mac) | 19 and 34 ms |
| 95 in 100 within | 258 ms | 190 ms |
| Longest | 476 ms | 707 ms |

The connection used in the second column was made just before the Mac left its network, and it stayed up through that.

**Your check:** the link came back after every interruption. With the iPhone off every network, moves resumed 8, 23 and 32 s after the three breaks. The wait is the test app's: it announces itself again only every 30 s, and the Mac connects within 1 s of that. Flight mode was switched on while both were off their networks, without breaking the link.

### Question 2: iCloud

**Yes, it carries records both ways, in both of Apple's areas.** The layout is now permanent (D-054). No saved change was lost.

| | Development area | Permanent area |
|---|---|---|
| Saved and arrived, each way | 99 | 101 |
| Running at the same time | 200 moves over the link | nothing else |
| Saving to iCloud, median | 1.2 s (iPhone), 1.3 s (Mac) | 1.2 s on both |
| To the iPhone: brought by an announcement | 94 of 98, median 2.2 s, longest 3.8 s | 94 of 100, median 2.0 s, longest 2.9 s |
| To the Mac: brought by an announcement | 2 of 99 | 2 of 100 |
| To the Mac: brought by asking, median | 11.5 s | 11.4 s |
| Longest wait on the Mac | 92 s, the last one, after the run had stopped asking | 42 s |

The arrival counts leave out each run's first change. Both devices asked iCloud after 10 s of quiet.

- **Announcements do reach an app installed from Xcode, also in the permanent area.** On the iPhone they nearly always came. On the Mac they mostly did not reach the machine at all. The cause is unknown.
- **Apple's engine does not fetch on demand.** Told to fetch without an announcement, it did not contact iCloud. The app therefore reads iCloud's database itself, with a bookmark of its own, and that brought every change.
- **The first start after making the container stalled.** For about 100 s the engine reported the container and the account as not ready. It did not happen again.
- **The permanent layout** is one record type, `Item`, with `v` and encrypted `body`. The two indexes and the public-database permissions that Apple's tools added were removed before deploying.

The trial records were deleted from both areas.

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
- A Mac that the iPhone refuses tries again about once a second, without waiting longer each time.
- After the iPhone was locked or used for something else, moves can take about 30 s to resume. The app should announce itself again as soon as it returns to the front.
- A new connection with both devices already off every network is untested (issue #1).
- The test version doesn't upload its key again by itself (D-057). That comes with pairing.
- Apple's contrast check faults "Turn board" in Dark in some runs on the iPhone 17 simulator. It does the same on `main`.
- The tests and the test version need `Scripts/fetch-dependencies.sh` first.
- A change made on the iPhone takes about 11 s to show on the Mac while the Mac asks every 10 s. Asking every 30 s (D-056), it can take about 30 s, which is the target.

### Changes to the plan

You accepted all three on 27 December 2026.

1. **The iPhone announces and the Mac calls** (D-055).
2. **The app asks iCloud every 30 s while it's open** if nothing was announced, besides asking when you open it (D-056).
3. **The app uploads its key again** if the other device's key or the device itself hasn't appeared after a minute (D-057).

Memory needs no change: 153 MB stays, against a target of 200 MB.
