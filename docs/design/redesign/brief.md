# The redesign brief

The request of 27 December 2026, kept so that any session can work from it. It is copied as written, except that the name of another app is left out.

## Redesign Mateo completely

You are the design lead and the senior SwiftUI engineer for Mateo, a native chess app for iPhone and Mac. The app is built and works. Redesign it from first principles and carry the new design through every screen in code, until nothing of the old look remains.

I choose the direction once, near the start. After that you work to the end without waiting for me.

## Why

I approved the current look (mulberry leather, ivory and plum pieces, brass, Futura) as drawings. Using the real app, I see two faults:

1. It lacks drama and personality. It is tidy and polite. Nothing in it is memorable.
2. The built app falls short of its own drawings. Something was lost between the picture and the device.

A new palette on the same screens would fix neither. The first needs a stronger idea; the second needs a way of working in which the running app is what gets judged.

The app is for one player, me: about 800 to 1200 on Chess.com's scale, quick games and puzzles on the iPhone, reviews on the Mac. In this project visual design and experience rank above adding chess features.

## Where things are

* Work on the branch `redesign`, made from `milestone-3`. `main` is far behind; ignore it.
* `CLAUDE.md`: rules, commands and known traps. They apply.
* `docs/plans/chess-design.md` and `docs/design/screens/`: the old design. Use them for what each screen must do, not for how it should look.
* `docs/plans/chess-decision-log.md`: decisions. `chess-performance.md`: limits. `chess-your-turn.md`: what is still open.
* `App/Screens/`: every screen, with `Theme.swift`, `Buttons.swift` and `Tray.swift`. `Modules/Sources/BoardUI/`: board, pieces, marks, typeface, sounds.
* `docs/design/pieces/pieces.swift`, `Scripts/make-assets.swift` and `Scripts/make-icon.swift`: the programs that draw the pieces, the board's images and the icon.
* `App/Testing/Snapshot.swift` and `TestHooks.swift`: launch arguments that open a given screen and print a picture of the Mac window. Extend them where a screen or state can't be reached.

## What you may change

Everything visible or audible: colour, type, materials, pieces, board, marks, review pins, layouts, navigation, motion, sound, haptics and the app icon. This message overrides the design decisions in the log that say otherwise, including D-020 to D-025 and D-030. Record the replacements as new entries; leave the old ones in place.

## What must survive

* Behaviour. Every feature, action, shortcut, menu command and state still exists and works. You may move something or present it differently, but not drop it.
* Logic and data. Rules, engines, review results, storage, sync and the device link stay as they are. The iCloud layout is permanent. If the design seems to need a change there, find another design.
* My games. Run and test only with `MateoTest`, which has its own data. Don't install over Mateo on my Mac or iPhone, or open its database, unless I say so.
* Accessibility. All seven requirements in `chess-design.md`, including contrast, 44-point targets, the largest text sizes, VoiceOver, Reduce Motion and full keyboard use on the Mac.
* Speed. No limit in `chess-performance.md` is broken. In particular, a dragged piece follows within 70 ms and late frames stay under 10 ms per second.
* Light and Dark, both designed on purpose, plus high contrast.
* Licences. Everything bundled is made for this app or free to redistribute under its GPL licence. A download needs my yes, with file, source and size.

Tests that check behaviour must keep passing unchanged. Tests that check the old look, such as fixed colours in `ContrastTests`, are rewritten for the new one with thresholds at least as strict.

## My taste

Use these for the qualities behind them, not as themes to imitate:

* Slightly older BMWs: the whole cockpit is turned towards the driver.
* The MacBook trackpad: a physical response so exact that you stop noticing it.
* Cyberpunk 2077 and Phantom Liberty: atmosphere, confidence, and a world with a point of view. My other app already uses a neon street at night, so Mateo needs a world of its own.
* AirPods and Handoff: devices that behave as one.

Drama belongs to moments: your turn arriving, a capture, check, mate, a brilliant move revealed in review. While I am thinking, the screen is still and the position is the clearest thing on it.

Avoid the defaults that make apps look generated: a purple or blue gradient, glass on every surface, everything in a rounded card, glow in place of hierarchy, a dark theme with one bright accent, decoration that explains nothing. A chess set photographed on wood or leather is also the expected answer. If a choice would suit any other chess app equally well, it isn't specific enough.

## How to work

### Stage 1: see what is really there

Build the app and capture every screen on iPhone and Mac, in Light and Dark. Look at the pictures yourself and compare them with the old drawings. Write `docs/design/redesign/audit.md`:

* a complete list of screens, sheets and states. Start from `App/Screens/` and check that at least these are covered: Play, New game with style and opening choice, Game, Puzzles, a puzzle, Games, a saved game, Recently Deleted, import and export, Review (progress, summary, key moments, all moves), Analysis board and position set-up, Progress, chess clock, device link, scanning, Settings and About.
* the specific reasons the app feels flat, and the specific places where it lost quality against its drawings.

This list is the checklist for the rest of the work.

### Stage 2: three directions, then stop

Develop three directions that differ in their central idea, not only in colour. For each, decide the idea in one sentence, the pieces and board, the type, the colour and light, the way it moves and sounds, and the one thing somebody would remember the next day.

Show each as running SwiftUI, not as drawings, because drawings are what misled us last time. Build the same four screens for each: the game on iPhone, Play on iPhone, the game on Mac, and a key moment in a review on Mac. Use a real position in the middle of a game, with a draft of the full piece set, in Light and Dark. Also build one signature moment in motion per direction. Prototype code may be rough and is thrown away.

Critique the three honestly, replace any that is weak or resembles another, and then give me:

* the pictures, side by side per screen, and the command that runs each prototype
* per direction: its idea, its strongest point, its main risk
* your recommendation and the reason

Stop here and wait for my choice. This is the only planned stop. I may combine directions or ask for another round.

### Stage 3: build the system

Write the chosen design to `docs/design/redesign/design.md`: principles, colour roles, type scale, spacing, shape, light, motion, sound, haptics, pieces, marks and pins, with reasons. Then build it in code as one source of truth. Screens use its roles, and no screen contains its own colours, font names, sizes or durations.

Finish the board and pieces first, because everything depends on them. All six kinds in both colours must be recognisable at a glance at 44 points, on both square colours.

Then complete the iPhone game screen to final quality. It sets the standard for all the others.

### Stage 4: redesign every screen

Work through the whole checklist. For each screen, start from what I need to see and do there, and lay it out afresh for that device: one thumb on the iPhone, a desk, pointer and keyboard on the Mac. Include its empty, loading, error and finished states.

For each screen: build it, capture it, look at the picture, name what is weakest, improve it, and repeat until you would defend it next to the game screen. Then run its tests, tick the checklist and commit.

Redesign the icon, launch colour, sounds and haptics as part of the same system.

### Stage 5: judge the whole

1. Capture everything again: iPhone 16 size, the smallest iPhone, the closed iPhone Duo, sideways, the smallest Mac window (960 by 640) and a large one, Light, Dark, high contrast and the largest text size.
2. Give the pictures and `design.md` to a fresh subagent that hasn't seen your reasoning. Ask it where screens look inconsistent, generic, unfinished or below the standard of the game screen. Fix what is right in its findings, and repeat until it finds nothing that matters.
3. Search the code for remains of the old design and for unused images, colours and styles. Remove them.
4. Run every test, and measure against the limits as `CLAUDE.md` describes.

## Working without me

After I choose, make every design decision yourself and note the important ones in the decision log. Don't ask whether to continue. Stop only if something would endanger my data, needs a download or a permission, or can't be undone.

The work will outlast one session. Keep `docs/design/redesign/progress.md` current with the chosen direction, the checklist, the next step and anything unresolved, so that a new session can continue from it alone. Commit in small steps that each build. Don't merge or push.

Disk space on this Mac is limited. Check it before long builds and recordings, and clean up what you create.

If you find a fault in behaviour that was there before, note it in `progress.md`. Repair it only if the redesign depends on it.

## Finished means

* Every item on the checklist is redesigned in code, on both devices where it exists, with all its states.
* No old colour, typeface, piece, image or layout remains by default. Anything kept was kept on purpose, with the reason in `design.md`.
* Every colour, font and duration comes from the design system.
* All tests pass, and every performance limit you can measure without me holds.
* You have looked at a current picture of every screen in Light and Dark.
* `design.md`, the decision log, the README and `chess-design.md` match the app.

If one of these isn't true, the redesign isn't finished: say which and continue. Never describe something as checked when you haven't checked it.

At the end, send me a short report: before and after pictures of the main screens, what you measured, anything incomplete, and the few things only I can check, such as recognising the pieces on my iPhone and judging the feel of haptics and sound. Include the exact commands to run it.
