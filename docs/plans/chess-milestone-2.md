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
