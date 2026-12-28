# What needs you

Written on 27 December 2026. Everything else is built or waits for something on this list. What each milestone still lacks is in its own notes, `chess-milestone-<number>.md`.

## Already done

On 27 December you played games on both devices, with leaving, continuing, a call and a locked phone, went through reviews and approved the sounds and the three downloads (D-061).

The text of the AGPL licence is still missing, because gnu.org didn't answer all day. Until it does, About links to it.

## Try on the iPhone

1. **Scan your board:** Games, the plus, "Scan a board". The first time it asks before it downloads 23 MB. Count the wrong squares in about 20 photos in different light. In 16 of them there should be at most three.
2. **The chess clock:** ten moves at a real board
3. **A session of ten puzzles,** and today's puzzle on the Mac
4. **A night in the background and an hour of play** without Wi-Fi, for the battery
5. **VoiceOver:** a game, a review and a few puzzles by ear

## Try on the Mac

1. **Quick games** with the other styles, one hint and one draw offer
2. **The keyboard alone:** type moves such as Nf3 and press Return, in a game and in a review. The arrows step.
3. **A review** of one of your own Chess.com games. Is every reason true, and does it help?

## The new look

Built on 28 December from the `redesign` branch. It changes nothing in what is stored or synced.

1. **Pieces on the iPhone:** can you tell them apart at a glance, above all bishop, knight and pawn?
2. **Haptics and sounds:** a move, a capture, check, the end of a game
3. **Sliding and dragging pieces:** do they feel as smooth as before? In the simulator a sliding piece now drops a frame on some moves.
4. **The largest text size,** if you use it
5. **Measure** on the Mac and, if you want the test version there again, on the iPhone: the commands are in [redesign/progress.md](../design/redesign/progress.md)

## Bring

- **Your Chess.com games** as a PGN file, for the import

## Try on both together

1. **iCloud:** switch it on in Settings on both. Then 100 changes, and some made in flight mode. It uses your real iCloud account, so it wasn't touched.
2. **A game between Mac and iPhone,** with Mateo open on both, with a lock, a call and a walk to another room

Both are in Mateo itself now (D-064). Before you switch iCloud on, export all games on each device: Games, the plus, "Export all games".

## Before the release

- **A week of ordinary use** without a lost game or a fault that stops you
- **Your yes to publishing.** What's prepared and what isn't is in the [release notes](chess-release.md).

## Look over

- **The choices made without you.** They're listed in each milestone's notes and stand unless you object. The largest ones:
  - The Mac has the sidebar as drawn, not Apple's own.
  - A missed chance shows only the summary until you've found the move or asked for it.
  - After a finished game Review stands first, but nothing opens by itself.
  - Games between your devices allow no takebacks and no hints.
- **Merging.** Everything is on the branch `milestone-3`, on this Mac and in your private GitHub repository. It isn't in `main` yet.

## Tidy up, if you like

- **A macOS question may still be open** on the screen. One of the test runs caused it.
- **Disk space:** about 11 GB is free on the Mac.
- `~/Library/Containers/app.mateo.chess.sandboxcheck` and `~/Library/Containers/app.mateo.chess.test` are left from the test versions and can go.
