# Public release 1.0.0 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans, run inline. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Mateo public on GitHub, on a small website, and uploaded to App Store Connect for iPhone and Mac, ready for Submit.

**Architecture:** Changes to the app are small and tested first. Store pictures come from the existing `Scripts/capture.sh` laid into frames by a new Swift script. The website is static files in `site/`, with its pieces exported from the app's own drawing code.

**Tech Stack:** Swift 6, SwiftUI, XcodeGen, HTML, CSS, plain JavaScript (`node --test`), Vercel CLI, `gh`, `xcodebuild`.

**Spec:** [chess-public-release.md](chess-public-release.md)

## Global Constraints

- Version `1.0.0`, build `1`. Bundle identifier `app.mateo.chess`. iOS 27.0, macOS 27.0, Apple silicon.
- Branch `release-1.0` from `redesign`. `main` moves only in task 7, by fast-forward. The main checkout's staged files are not touched.
- No team identifier, device identifier or home folder in committed files. The contact address appears only in `site/support.html`, `site/privacy.html` and `PRIVACY.md`.
- Documents: British spelling, sentence case, no em dashes. App and store wording: US English.
- Store metadata names no other company's product. It does not say "Chess.com" or "Lichess".
- Website: no cookies, no analytics, no requests to other hosts.
- Downloads already approved: the AGPL-3.0 text and the Archivo font with its licence. Anything else needs a new yes.
- Keep at least 2 GB free. Delete only build folders and captures this work made.

## Review Focus

- A stranger's clone without `Config/Local.xcconfig` builds for the Mac and the simulator (task 6).
- iCloud switched on with no iCloud account signed in: a message, never a crash or a lost game (task 1).
- App Review runs the iPhone app on an iPad: every screen reachable (task 1).
- The website with JavaScript off or Reduce Motion: all words and both links readable (task 3).
- The scanning model download with no network: an explanation and a way back (task 1, existing screen tests).

## Tasks

### Task 1: The app at 1.0.0

**Files:** `project.yml`, `App/PrivacyInfo.xcprivacy` (new), `App/Screens/AboutScreen.swift`, `App/Licenses/AGPL-3.0.txt` (new), `Tests/AppTests/ReleaseTests.swift` (new), `Mateo.xcodeproj` (generated).

**Interfaces produced:** `AboutScreen.Links.site`, `.privacy`, `.support`, `.source` (`URL`), with `site = https://mateo-chess.vercel.app` (or the name Vercel gives) and `source = https://github.com/BorisSavianov/mateo`.

- [ ] Choose the site's address: `curl -sI https://mateo-chess.vercel.app` answers 404 when free; `vercel project add mateo-chess`.
- [ ] Write `ReleaseTests`: `versionIsRelease` (bundle version is `1.0.0`), `everyLicenceIsInTheApp` (every `AboutScreen.Part.all` whose licence is GPL, AGPL or MIT has a `file` that loads non-empty), `aboutLinksAreHTTPS`, `privacyManifestCollectsNothing` (bundled `PrivacyInfo.xcprivacy` has `NSPrivacyTracking` false and empty `NSPrivacyCollectedDataTypes`). Run `MateoTest` tests; expect failure.
- [ ] Set `MARKETING_VERSION: "1.0.0"`; add the AGPL file and point the Maia-3 line at it; add the three links and "Source code" rows to About.
- [ ] Build Release, list required-reason symbols with `nm -u` on both binaries, and declare exactly those categories in the manifest.
- [ ] `xcodegen generate`, run `ReleaseTests` and the About screen tests; expect pass.
- [ ] Check there is a test for iCloud without an account; add `StorageTests` or `AppTests` case `cloudWithoutAccountKeepsGames` if not.
- [ ] Run the app in an iPad simulator and photograph Play, a game, Puzzles, Games and About; repair what can't be reached.
- [ ] Commit `Make the app 1.0.0, with its privacy manifest and links`.

### Task 2: Store pictures and banners

**Files:** `Scripts/capture.sh` (only if a state is missing), `App/Testing/TestHooks.swift` (only if sample names must change), `Scripts/store-pictures.swift` (new), `store/screenshots/{iphone-6.9,iphone-6.3,mac}/`, `store/banners/`.

**Interfaces produced:** `swift Scripts/store-pictures.swift <captures> store` writes all pictures; `docs/pictures/` holds the ones the README and site use.

- [ ] Build `MateoTest` for simulator and Mac into `build/dd`.
- [ ] Capture states `play game puzzle review-summary review-moment review-answer progress new` on "iPhone 18 Pro Max" and "iPhone 18 Pro", and `play game review-moment review-moves analysis progress` on the Mac with `-x "-size 1440x900"`. Look at every capture. No "Chess.com", no personal names, no test wording.
- [ ] Write the composing script: paper `#ECEBE7`, ink `#101012`, vermilion `#C52E13`, SF Compressed Black headlines, one chess sign stamped per picture, no alpha channel.
- [ ] Verify: `sips -g pixelWidth -g pixelHeight -g hasAlpha` gives 1320×2868, 1206×2622, 2880×1800, 1280×640, 1200×630 and `hasAlpha: no`. Look at every output.
- [ ] Commit `Add the store pictures and the script that makes them`.

### Task 3: The website

**Files:** `site/{index.html,privacy.html,support.html,style.css,game.js,vercel.json}`, `site/fonts/`, `site/img/`, `Scripts/make-site-assets.swift`, `Tests/site/game.test.mjs`.

**Interfaces produced:** `game.js` exports `moves` (33 plies, each `{from, to, san, also?}`), `positionAfter(ply) -> {square: pieceCode}`; `site/img/pieces.svg` with symbols `wK wQ wR wB wN wP bK bQ bR bB bN bP`.

- [ ] Write the test: `positionAfter(33)` equals the placement `1n1Rkb1r/p4ppp/4q3/4p1B1/4P3/8/PPP2PPP/2K5`; `moves[30].san === "Qb8+"`; `moves[32].san === "Rd8#"`; `positionAfter(23)` has the white king on `c1` and a rook on `d1`. Run `node --test Tests/site/`; expect failure.
- [ ] Write `game.js`; run; expect pass.
- [ ] Export the pieces from `PieceShapes.swift` to `pieces.svg` and compare them with a capture.
- [ ] Write the three pages with the frontend-design skill.
- [ ] Serve locally and check in the browser: 375 and 1440 wide, light and dark, keyboard, reduced motion, JavaScript off, no console errors, no requests to other hosts, every link.
- [ ] Commit `Add the website: the Opera Game, played as you read`.

### Task 4: The public repository

**Files:** `README.md`, `CHANGELOG.md`, `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, `PRIVACY.md`, `THIRD-PARTY-NOTICES.md`, `APPSTORE-PERMISSION.md`, `.github/`, `CLAUDE.md`, `docs/plans/chess-decision-log.md`, `chess-release.md`, `chess-your-turn.md`.

- [ ] Write the files. The permission is a GPL section 7 additional permission for this project's own code only.
- [ ] Add D-070 to D-076 for the answers in the spec; D-004 and D-044 point to them.
- [ ] Look up whether GitHub's runners have Xcode 27. If they do, add a workflow running `swift test -c release`; if not, leave it out and say so.
- [ ] Commit `Prepare the repository for the public`.

### Task 5: The store listing

**Files:** `store/listing.md`, `store/text/{name,subtitle,description,keywords,promotional,review-notes}.txt`, `Scripts/check-listing.py`.

- [ ] Write the check: name and subtitle ≤ 30 characters, promotional ≤ 170, description ≤ 4000, keywords ≤ 100 bytes, review notes ≤ 4000 bytes, none contains `Chess.com`, `Lichess` or `Android`. Run; expect failure for missing files.
- [ ] Write the texts, age rating answers (4+) and privacy answer (data not collected). Run; expect pass.
- [ ] Commit `Add the store listing`.

### Task 6: Verify

- [ ] `cd Modules && swift test -c release`; app tests in `MateoTest` on the simulator with `-parallel-testing-enabled NO`; `node --test Tests/site/`; `python3 -I Scripts/check-listing.py`.
- [ ] Clone into the scratchpad without `Local.xcconfig`, build both platforms.
- [ ] Search all history of every branch to be published for the team identifier, device identifiers, the home folder, private keys and tokens; the address only in the allowed files. Look at every tracked picture.
- [ ] Run the code-review skill on `redesign..release-1.0`.

### Task 7: Publish

- [ ] Fast-forward `main` to `release-1.0` without checking it out; push `main`; make the repository public; set description, homepage and topics.
- [ ] `vercel deploy --prod` from `site/`; load all three pages from the public address.
- [ ] Tag `v1.0.0` and create the GitHub release from the changelog.

### Task 8: The Mac download

**Files:** `Scripts/make-dmg.sh` (new), `site/index.html`, `README.md`.

- [ ] Archive the `Mateo` scheme for macOS in Release, export with method `developer-id` and destination `upload` (Xcode may create the certificate: approved), then `-exportNotarizedApp`.
- [ ] `spctl -a -vv Mateo.app` says `accepted` and `source=Notarized Developer ID`; `codesign -d --entitlements -` shows the production iCloud environment.
- [ ] Make `Mateo-1.0.0.dmg` with the app and an Applications link, attach it to the `v1.0.0` release, link it from the site and README as `releases/latest/download/Mateo.dmg`.
- [ ] Download it from the public address and open it.

### Task 9: App Store Connect

- [ ] Archive both platforms in Release with `MATEO_DEVICES = YES`; check `codesign -d --entitlements -` shows the production environments.
- [ ] You sign in to App Store Connect in the browser pane. Create the record (name "Mateo", identifier `app.mateo.chess`, both platforms).
- [ ] `xcodebuild -exportArchive` with method `app-store-connect` and destination `upload`, for each platform.
- [ ] Fill the listing, pictures, age rating and privacy answers. Stop before Submit and list what only you can do.

### Task 10: Your GitHub profile

- [ ] Only when the site is live and there is a store page to link: add Mateo to the profile (profile repository README, pinned repository), with the site and store links.
