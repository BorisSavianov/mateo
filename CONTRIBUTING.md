# Contributing

Bug reports and small, focused pull requests are welcome.

## Before you start

- For a new feature, open an issue first. Mateo is kept deliberately small.
- Read [CLAUDE.md](CLAUDE.md): it holds the project's rules, commands and known traps.

## A pull request

- Add a test that fails without your change.
- Run `cd Modules && swift test -c release`, and the app tests if you touched `App/`.
- Run `xcodegen generate` after adding or removing files, and commit the project.
- Colours, type, sizes and durations come from `Modules/Sources/BoardUI/Design/`.
- Documents use British spelling; words in the app use US English.
- Leave your team identifier and device identifiers out of commits.

## Licence of your contribution

By contributing you license your work under the GNU GPL, version 3 or later, together with the [additional permission for Apple's stores](APPSTORE-PERMISSION.md). Without that permission it could not be part of the app in the App Store. Only contribute what you have the right to license this way.
