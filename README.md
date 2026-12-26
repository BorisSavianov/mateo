# Mateo

A chess app for Mac and iPhone. It is being built in milestones; see the [roadmap](docs/plans/chess-roadmap.md).

So far: a board on which you move both sides by the rules. There is no opponent and nothing is saved yet.

## Build

You need Xcode 27 and, to change the project file, [XcodeGen](https://github.com/yonaskolb/XcodeGen).

Open `Mateo.xcodeproj` and run the `Mateo` scheme. It builds for the Mac and the simulator as it is. For your own devices, copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and fill in your team.

After adding or removing a file, run `xcodegen generate`.

## Test

The rules and the board's logic:

```bash
cd Modules && swift test -c release
```

The app and its screens, in a simulator:

```bash
xcodebuild -project Mateo.xcodeproj -scheme MateoTest -destination 'platform=iOS Simulator,name=iPhone 17' test
```

One test compares the legal moves with Stockfish on 100,000 positions. It is skipped until you fetch Stockfish (about 99 MB):

```bash
Scripts/fetch-dependencies.sh
```

## The test version

`MateoTest` installs next to the app. It adds, on the iPhone, a piece check and a drag check, and these arguments:

| Argument | Does |
|---|---|
| `-position "<FEN>"` | starts from that position |
| `-moves "e2e4 e7e5"` | plays these moves from there, stopping at the first illegal one |
| `-measure` | measures start, frames, pauses, buttons, memory and processor use, prints them and quits |
| `-snapshot` | Mac only: prints the menus and a picture of the window, then quits |

## License

GPL v3 or later.
