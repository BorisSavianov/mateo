# Mateo

Native chess app for macOS and iPhone. The specification is `docs/plans/chess-specification.md`; where documents disagree, the newest entry in `docs/plans/chess-decision-log.md` counts.

## Rules

- Do not start a milestone until the user asks. Report anything incomplete as incomplete.
- Nothing becomes public before 1.0 (D-044). No personal names, team IDs or device identifiers in committed files.
- "Mateo" is a friend's nickname. His real name appears nowhere.
- Downloads need a yes that states the file, source and size.
- Documents: British spelling, sentence case, no em dashes. App wording: US English.
- Test first. Apart from the app, a module may import only ChessCore (a test enforces it).

## Commands

- `cd Modules && swift test -c release` (release, or the move-count tests are slow)
- `xcodegen generate` after adding or removing files; the project is committed
- App tests: scheme `MateoTest` with `-parallel-testing-enabled NO`
- `xcodebuild build` gives Debug for scheme `Mateo` and Release for `MateoTest`; tests are Debug. Pass `-configuration Release` for a copy to use, and check which `Debug*` or `Release*` folder you install from.
- Measure: run `MateoTest` with `-measure` (add `-slide-only` or `-start-only` to shorten it). Release build, real device, nothing else running.

## Things that cost time before

- The simulator can stay in Light after tests switch appearance. Shut it down and boot it.
- Apple's contrast audit reports the dark page's soft light as a fault, even on an empty screen. That one complaint is passed over in `audit(dark:)`; `ContrastTests` measures the words.
- An `.animation` on a view that holds text morphs the text on the processor. Put it on the background.
- Instruments leaves `instruments*.ktrace` files of up to several GB in `$(getconf DARWIN_USER_TEMP_DIR)`. They filled the disk once. Check after every recording.
- To record the iPhone, launch the app with `devicectl`, then attach `xctrace` to its process number. Launching through `xctrace` crashed it.
