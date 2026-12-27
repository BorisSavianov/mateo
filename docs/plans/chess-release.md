# Release 1.0: preparation. Progress

**Goal:** a finished app on both devices, and code that anyone can read and build.

**Spec:** [roadmap](chess-roadmap.md#release-10).

**Status: prepared as far as it goes without you.** Nothing is public. The release itself comes after the open checks in [what needs you](chess-your-turn.md), a week of ordinary use and your yes to publishing.

## Done

| What | Result |
|---|---|
| The whole history searched for your team's identifier, your iPhone's, your email address, your home folder and private keys | None found, in no commit, no message and no file. The author is the noreply address of GitHub. So the public copy can keep its history. |
| A fresh copy without your accounts and without iCloud | Builds for the Mac and the simulator with the commands in the README, and starts in the simulator |
| The parts that come from others | Stockfish, Maia-3, GRDB, Lichess's puzzles and opening names, and ChessQ. All six lines of About name their licence. |
| Instructions, known limits, technical overview | In the [README](../../README.md) and the [overview](../technical-overview.md) |
| Every screen on an iPhone 18 Pro, an iPhone 17e and a closed iPhone Duo | All 89 screen tests pass on the 18 Pro. On the other two the 66 tests of the app's own screens pass. Two faults on small screens were found and repaired. |
| A database that can't be used at the start | Four cases with their own screen tests: damaged with and without a copy, no room, and a newer version |
| 20,000 games on the real screen | The list opens in 0.09 s at worst on both devices, and a search takes 0.04 s |
| An update from an earlier milestone's database | There has only been one layout, so nothing had to be converted. Changing a layout is tested with made-up ones. |

The fresh copy used the large files already on this Mac. The script compared them with their recorded fingerprints and downloaded nothing. Converting Maia-3 from its weights was not repeated.

## Not done

- **The text of the AGPL in About.** gnu.org hasn't answered on any try on 27 December. Until then About links to it.
- **All limits once more on both devices,** with battery and heat, and a night in the background
- **A game, a review and a puzzle session with VoiceOver, and on the Mac with the keyboard alone**
- **iCloud and the game between your devices in the real app.** One setting adds them (D-063), after both have worked in the test version.
- **Your week of ordinary use** (A-035)
- **Your yes to publishing.** Once the code is public, it can't be taken back.
