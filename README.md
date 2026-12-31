<p align="center">
  <img src="docs/pictures/banner.png" alt="Mateo: chess that says it out loud" width="100%">
</p>

<p align="center">
  A chess app for iPhone and Mac that plays like a person, tells you why a move was wrong, and stamps the good ones.<br>
  Free, open source, no accounts, no ads, no tracking.
</p>

<p align="center">
  <a href="https://mateo-chess.vercel.app">Website</a> ·
  <a href="https://github.com/BorisSavianov/mateo/releases/latest/download/Mateo.dmg">Download for Mac</a> ·
  <a href="https://mateo-chess.vercel.app/support">Help</a> ·
  <a href="https://mateo-chess.vercel.app/privacy">Privacy</a>
</p>

On the App Store it is called **Mateo Chess**. The iPhone and Mac versions are on their way, and the link will be added here. China mainland is left out: the store asks for filings there that this project doesn't have.

<p align="center">
  <img src="store/screenshots/iphone-6.3/01-play.png" alt="A game against a human-like opponent" width="32%">
  <img src="store/screenshots/iphone-6.3/02-review.png" alt="A review with the reason for a move" width="32%">
  <img src="store/screenshots/iphone-6.3/03-puzzles.png" alt="A puzzle" width="32%">
</p>

## What it does

- **Play** a human-like opponent (Maia-3) at the strength, style and opening you choose, or Stockfish at full strength.
- **Review** a finished game: the moments that decided it, the better move, how often players at your level find it, and a reason when one can be proved.
- **Learn** the middlegame and the endgame in twelve lessons on the board, and ask "What's the plan?" of your own positions.
- **Practise** with 150,000 puzzles from Lichess and new ones made from your own mistakes.
- **Play across your devices:** one side on the Mac, one on the iPhone, directly over the local network. The two know each other through iCloud Keychain, or you pair them by checking that both show the same six-digit code.
- **Bring a real board:** read a position from a photo with the iPhone, or use the iPhone as a chess clock.
- **Keep your games:** import and export PGN, and, if you switch it on, keep both devices in step through your own iCloud.
- **Compare puzzle ratings:** one Game Center leaderboard, if you're signed in. It is in the App Store versions only, because Apple doesn't allow it in the Mac download.

Everything runs on your device.

## You need

macOS 27 on a Mac with Apple silicon, or iOS 27 on an iPhone.

## Known limits

- It has been used on one Mac (M4) and one iPhone (iPhone 16). The link between the two has only been used on that pair. The iPhone's screens are also tested in the simulator. Other devices may be slower than the [performance targets](docs/plans/chess-performance.md).
- There is no iPad layout and no Intel Mac.
- iCloud sync is new. It is off until you switch it on. Export your games first.
- Reading a position from a photo has seen little real use. It needs a 23 MB download, which the app asks for. The Mac doesn't offer it.
- The computer's strength and your accuracy are estimates.
- Exporting 1,000 games takes two to three seconds.

## Build

You need Xcode 27 and, to change the project file, [XcodeGen](https://github.com/yonaskolb/XcodeGen).

Before the first build of the tests or the test version, fetch Stockfish with its network (about 99 MB) and the weights of Maia-3, the opponent (92 MB):

```bash
Scripts/fetch-dependencies.sh
```

Then convert the weights once. This needs Python and a few packages of its own (PyTorch and Apple's converter):

```bash
python3 -m venv Vendor/venv
```

```bash
Vendor/venv/bin/pip install torch==2.16.0 coremltools==9.0 chess==2.0.0
```

```bash
Vendor/venv/bin/python Scripts/maia/convert.py
```

Open `Mateo.xcodeproj` and run the `Mateo` scheme. It builds for the Mac and the simulator as it is. For your own devices, copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and fill in your team.

After adding or removing a file, run `xcodegen generate`.

`Config/Local.xcconfig` also says what your developer account allows (`MATEO_ACCOUNT`): `none` builds without one, `team` lets the two devices pass each other their keys through iCloud Keychain, and `icloud` adds iCloud in your own container. The test version uses it as it is. For the app itself, also set `MATEO_DEVICES = YES`, and deploy the container's layout to production first, in Apple's CloudKit console. `MATEO_GAME_CENTER = YES` adds the leaderboard, for an App Store build.

## Test

The modules:

```bash
cd Modules && swift test -c release
```

The app and its screens, in a simulator:

```bash
xcodebuild -project Mateo.xcodeproj -scheme MateoTest -destination 'platform=iOS Simulator,name=iPhone 17' -parallel-testing-enabled NO test
```

The website:

```bash
node --test "Tests/site/*.test.mjs"
```

One test compares the legal moves with the Stockfish program on 100,000 positions, and is skipped if the script could not build it. The tests of Maia-3 are skipped until its weights are converted. Two more play 2,000 whole games, take several minutes and run only when asked:

```bash
cd Modules && MATEO_LONG=1 swift test -c release --filter WholeGameTests
```

## The test version

`MateoTest` installs next to the app. It adds a devices screen (the board follows the other device over the link or through iCloud), on the iPhone also a piece check and a drag check, and these arguments:

| Argument | Does |
|---|---|
| `-position "<FEN>"` | starts from that position |
| `-moves "e2e4 e7e5"` | plays these moves from there, stopping at the first illegal one |
| `-measure` | measures start, frames, pauses, buttons, memory and processor use, prints them and quits |
| `-snapshot` | Mac only: prints the menus and a picture of the window, then quits |
| `-devices` | opens the devices screen; with `-link` or `-cloud` starts that way of following |
| `-run-link 100`, `-run-cloud 100` | each device makes that many moves by itself (0: until stopped) |
| `-cloud-send-now` | sends to iCloud without waiting for Apple's engine |
| `-ask-after 30`, `-pace 1` | seconds of quiet before asking iCloud; seconds before this device's next move through iCloud |
| `-cloud-clean` | deletes the trial records |
| `-republish-key`, `-new-key` | uploads this device's link key again, or replaces it |
| `-engine-memory` | opens and closes Stockfish ten times and prints the memory used |

The devices screen writes what happens to `devices.jsonl` in the app's Documents folder.

## How it was made

The [technical overview](docs/technical-overview.md) explains how it is put together, and the [design](docs/design/redesign/design.md) says how it looks, moves and sounds. The pieces, the icon and the sounds are drawn and calculated by the code in this repository. The working documents, from the first [decision](docs/plans/chess-decision-log.md) to this release, are in [docs/plans](docs/plans).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Security reports: [SECURITY.md](SECURITY.md).

## Licence

Mateo is free software under the [GNU GPL, version 3 or later](LICENSE), with one [additional permission](APPSTORE-PERMISSION.md) for Apple's stores that covers Mateo's own material only. The parts that come from others keep their own licences: see [third-party notices](THIRD-PARTY-NOTICES.md).

For Mateo, who got me playing again, and who'd sooner sacrifice his queen than his tiramisu.
