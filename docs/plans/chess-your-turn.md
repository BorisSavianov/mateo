# What needs you

Written on 27 December 2026. Everything else is built or waits for something on this list. What each milestone still lacks is in its own notes, `chess-milestone-<number>.md`.

## Already done

On 27 December you played games on both devices, with leaving, continuing, a call and a locked phone, went through reviews and approved the sounds and the three downloads (D-061).

The text of the AGPL licence is still missing, because gnu.org didn't answer all day. Until it does, About links to it.

## Try on the iPhone

1. **Scan your board:** Games, the plus, "Scan a board". The first time it asks before it downloads 23 MB. Count the wrong squares in about 20 photos in different light. In 16 of them there should be at most three.
2. **The chess clock:** ten moves at a real board
3. **A session of ten puzzles,** and today's puzzle on the Mac
4. **40 reviews in a row,** with the iPhone on power, unlocked and left alone for about 25 minutes. Claude starts them. They show whether the iPhone and the Mac give the same labels.
5. **A night in the background and an hour of play** without Wi-Fi, for the battery
6. **VoiceOver:** a game, a review and a few puzzles by ear

## Try on the Mac

1. **Quick games** with the other styles, one hint and one draw offer
2. **The keyboard alone:** type moves such as Nf3 and press Return, in a game and in a review. The arrows step.
3. **A review** of one of your own Chess.com games. Is every reason true, and does it help?

## Bring

- **Your Chess.com games** as a PGN file, for the import

## Try on both together

1. **iCloud:** switch it on in the test version's Settings on both. Then 100 changes, and some made in flight mode. It uses your real iCloud account, so it wasn't touched.
2. **A game between Mac and iPhone,** with Mateo Test open on both, because only the test version has it, with a lock, a call and a walk to another room

Once both work, one setting puts them into the app itself (D-063). iCloud also needs one press of "Deploy" in Apple's console, which Claude leaves to you.

## Before the release

- **A week of ordinary use** without a lost game or a fault that stops you
- **Your yes to publishing.** What's prepared and what isn't is in the [release notes](chess-release.md).

## Look over

- **The choices made without you.** They're listed in each milestone's notes and stand unless you object. The largest ones:
  - The Mac has the sidebar as drawn, not Apple's own.
  - A missed chance shows only the summary until you've found the move or asked for it.
  - After a finished game Review stands first, but nothing opens by itself.
  - Games between your devices allow no takebacks and no hints. They're only in the test version until you've played one.
- **Merging.** Everything is on the branch `milestone-3` on this Mac. It isn't on GitHub and not in `main`.

## Tidy up, if you like

- **A macOS question may still be open** on the screen. One of the test runs caused it.
- **Disk space:** about 9 GB is free on the Mac.
- `~/Library/Containers/app.mateo.chess.sandboxcheck` is left from a trial and can go.
