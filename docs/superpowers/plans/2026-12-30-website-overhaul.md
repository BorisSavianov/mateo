# Website overhaul implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task by task. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Publish the playable review design at mateo-chess.vercel.app.

**Architecture:** A static site in `site/`, no build step. Pure logic (`game.js`, `puzzle.js`) is tested with `node --test`; the DOM modules draw on it.

**Tech stack:** HTML, CSS 3D transforms, ES modules, Web Animations.

**Spec:** `docs/design/website.md`

## Global constraints

- No outside requests, inline script or inline style (the content security policy is `default-src 'self'`).
- No new downloads. US English on the site, British in documents, no em dashes.
- No personal names, team IDs or device identifiers beyond the published contact address.

## Review focus

- A tap during the opening replay skips to the puzzle and is not lost.
- Fast scrolling or repeated clicks leave the board on the right position.
- Resizing mid-review keeps the board and words inside the screen.
- Blocked or missing audio never breaks play.
- Without JavaScript the page reads and the download works.

### Task 1: The game's data and the puzzle

**Files:** modify `site/game.js`; create `site/puzzle.js`, `Tests/site/puzzle.test.mjs`; modify `Tests/site/pages.test.mjs`.

**Interfaces:** `marks`, `evals`, `positionAfter(ply)`, `notation(ply)`, `chance(ply): 0..100`, `score(ply): string`; `LEGAL[30|32]`, `start(): state`, `pick(state, square): {state, events}`, `reply(state): {state, events}`, `hint(state): {from, to}`.

- [ ] Write failing tests for the 16 queen moves, a wrong move leaving the position, `b3-b8` reaching ply 31, the forced reply, `d1-d8` finishing, and scores `+5.7`, `#2`, `#`.
- [ ] Run `node --test "Tests/site/*.test.mjs"`, see them fail, implement, see them pass, commit.

### Task 2: The board and the first screen

**Files:** create `site/board.js`, `site/hero.js`, `site/sound.js`, `site/sounds/*.wav`; rewrite `site/index.html`, `site/style.css`, `site/page.js`.

**Interfaces:** `createBoard(element, {onPick}): {show(ply, {animate}), mark(square, sign), classes(map), camera({tilt, spin, scale, focus}), arrow(from, to), topple(square)}`; `play(name)`, `setMuted(flag)`.

- [ ] Test that every sound and picture the scripts name exists, and that nothing loads from another host.
- [ ] Build, check in the browser at 1440 and 390, commit.

### Task 3: The review

**Files:** create `site/review.js`; modify `site/index.html`, `site/style.css`.

- [ ] Test that the five chapters stand on plies 12, 19, 25, 31, 33 and print those moves.
- [ ] Build, check scrolling, graph buttons and arrow keys, commit.

### Task 4: The app, the rest, the finale

**Files:** create `site/showcase.js`, `site/img/app/*.webp`; modify `Scripts/make-site-pictures.sh`, `site/index.html`, `site/style.css`.

- [ ] Cut pictures from `store/screenshots`, build tabs, clock, devices, scan and send, check, commit.

### Task 5: The other pages, verification, publishing

- [ ] Restyle `support.html`, `privacy.html`, `404.html`.
- [ ] Check desktop, phone, dark, reduced motion, keyboard, console; record D-081.
- [ ] Fetch, rebase, push to `main`, check the live pages answer and play.
