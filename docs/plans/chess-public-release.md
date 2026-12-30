# Public release 1.0.0: design

Written on 30 December 2026 from your answers. You asked for the work to follow the interview directly, so it does not wait for a separate approval of this document.

## Why

Mateo becomes a public project: anyone can read and build the code, and anyone with a supported iPhone or Mac can get it from the App Store.

## Goals

1. The repository is public, tidy and buildable by a stranger, tagged `v1.0.0`.
2. Version 1.0.0 is uploaded to App Store Connect for iPhone and Mac, with a complete listing ready for you to press Submit.
3. Screenshots and banners made from the running app.
4. A small, expressive website with a support page, a privacy policy and a direct download of the Mac app.
5. When the site is live and there is a store page to link, your GitHub profile names Mateo.

**Not goals:** new chess features, an iPad layout, other languages, a video preview, accounts, analytics.

**Failure even if it works:** something private becomes public; the listing or site claims something the app does not do; a generic-looking site.

## Your decisions

| Question | Answer |
|---|---|
| Features in 1.0.0 | All of them, iCloud sync and scanning included. You confirmed that the game between Mac and iPhone works. |
| Developer account | Enrolled as a person, so your legal name shows as the seller. |
| GPL and AGPL on the App Store | Submit and accept the risk that an author asks Apple to remove the app (R-001). |
| Website | On Vercel, built around one played game. |
| Public contact | Your Proton address, on the support and privacy pages. |
| Internal documents | All stay in the public repository, with their history. |
| Go-ahead | Publish the repository, deploy the site and upload both builds without asking again. You press Submit. |
| Mac download | Added later the same day: a DMG, signed with a Developer ID certificate that Xcode may create, and notarised. |
| GitHub profile | Added later the same day: updated last. |

**Stated once, because it affects other people:** iCloud sync has not been tried on your devices, and the week of ordinary use (A-035) has not happened. It is off until a user switches it on.

These replace D-004 (no App Store in 1.0) and settle D-044 (public with 1.0). The contact address contains your surname, so it is the one exception to the rule in `CLAUDE.md` about personal names.

## Approaches

**Website.** (a) Hand-written HTML, CSS and JavaScript with no build step. (b) Astro or Next. Picked (a): three pages need no framework, and nothing has to be installed or updated.

**Store pictures.** (a) A Swift script that lays real captures into frames. (b) HTML frames photographed in a browser. (c) A design tool by hand. Picked (a): it can be run again after any change, and it may use Apple's fonts, which a web page may not.

**Public history.** (a) Keep it. (b) Start from one commit. You chose to keep everything, so the history is searched again for private data before the repository opens.

## What gets built

### The app

- Version 1.0.0, build 1.
- A privacy manifest (`App/PrivacyInfo.xcprivacy`) listing the required-reason APIs the built app really uses, and no collected data.
- About gains: privacy policy, support, source code, and the AGPL's text in the app instead of a link.
- The store build is made with `MATEO_DEVICES = YES` and the production iCloud environment. The defaults for a stranger's build stay as they are.
- Fix whatever App Store validation reports.

### The repository

README with pictures, `CHANGELOG.md`, `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, `PRIVACY.md`, third-party notices, issue and pull request templates, an additional permission under section 7 of the GPL for distribution through Apple's stores (it covers only the project's own code, not Stockfish or Maia-3), and a continuous integration workflow if GitHub's machines have Xcode 27.

### Store material

- iPhone: 1320 × 2868 and 1206 × 2622, up to eight pictures. iPhone Duo pictures are optional until April 2027 and are made if the captures allow.
- Mac: 2880 × 1800.
- Banners: GitHub social preview (1280 × 640), link preview (1200 × 630), README header.
- Listing text in `store/`: name, subtitle, description, keywords, promotional text, review notes, age rating and privacy answers. No other company's product names in the metadata.

### The website

`site/`, deployed to Vercel. No cookies, no analytics, no third-party requests. Pages: `/`, `/privacy`, `/support`.

The front page is the Opera Game (Paris, 1858), played on a large board in the app's own pieces as you scroll. It was chosen because it is short, famous, and ends with a queen sacrifice (16. Qb8+!!) and mate (17. Rd8#), which is what the app's dedication jokes about. Key moves are stamped with chess signs, and each introduces one feature. Mate leads to the download and the source. Before the app is approved, the store button says it is coming. The Mac app can be downloaded directly; the file sits on GitHub Releases, because it is too large to serve from Vercel.

It must work on a phone and a desktop, in light and dark, with a keyboard, with Reduce Motion, and be readable with JavaScript off.

## Left to me

Words, layout, type sizes, which screens are pictured, file layout.

## What only you can do

Press Submit. In App Store Connect: sign in, accept agreements, declare that you are not a trader under the EU's Digital Services Act, and confirm the seller and copyright name.
