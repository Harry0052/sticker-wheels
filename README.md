# Sticker Wheels

**[Play it in your browser](https://harry0052.github.io/sticker-wheels/)**: on a computer it runs inside a phone frame (use the mouse as a finger); on a phone it opens full screen. No install, nothing to sign up for.


An original car-building game for children, for phones and tablets, built
with **Godot 4.7** and GDScript.

On a cardboard craft table, stick parts onto a car:
- a body: a box car, a bathtub, a banana or a big shoe;
- two wheels: buttons, donuts, monster tyres, roller wheels, gears;
- a booster: a spring, a rocket or a balloon;
- a topper, just for fun.

Then tap GO and watch it drive a short toy course. During the drive, tap the
big booster button once: the spring jumps, the rocket zooms, and the balloon
floats the same silly car over a bath.

When a car tips over, gets stuck, runs out of fuel or splashes, retry is
instant and keeps the car, or you can go back and swap a part. Finishing a
course wins new stickers and opens the next. There are four courses (the
Kitchen Table, Sandbox Hills, Bath Bridge and the Toy Shelf) and 15 stickers.
A scrapbook keeps five favourite machines.

Landscape only, and fully offline. There are no accounts, ads, analytics,
purchases, links or chat. The settings sit behind a grown-ups gate.

| Sticker Wheels | Build silly cars | Snap on stickers | A balloon changes everything | Rockets and springs | New stickers | Four courses | A scrapbook |
|---|---|---|---|---|---|---|---|
| ![](store/screenshots/01_sticker_wheels.png) | ![](store/screenshots/02_build_silly_cars.png) | ![](store/screenshots/03_snap_on_stickers.png) | ![](store/screenshots/04_a_balloon_changes_everything.png) | ![](store/screenshots/05_rockets_and_springs.png) | ![](store/screenshots/06_win_new_stickers.png) | ![](store/screenshots/07_four_toy_courses.png) | ![](store/screenshots/08_a_scrapbook_of_machines.png) |

## Status

Release candidate for a first small launch. What that means precisely:

- **Verified here:**
  - Automated tests of the rules:
    - invalid parts snap back;
    - one sticker is only ever in one place;
    - the physics respawns exactly, the same at any frame rate;
    - the booster fires once per run;
    - nothing finishes a failed run;
    - large hit boxes at six screen sizes with notch insets;
    - every course finishable with the stickers owned by then, with a forgiving booster window;
    - assist drive, progress, the scrapbook, save repair, random cars.
  - A content report that drives every possible car over every course.
  - An automated play-through with real touch input, at four landscape screen sizes, with larger text and on a simulated notched phone. It covers:
    - stickers dragged and tapped onto the car, a wrong drop, and a wheel moved between circles;
    - three courses, with the booster, a splash and an instant retry;
    - pause, the scrapbook, the album and the courses;
    - the grown-ups gate, and "All sound off".

    On every screen it checks that no child-facing text is smaller than 16 px, that all text has enough contrast, that every button and card is big, and that nothing leads outside the game.
  - A 20-minute random-input soak.
  - A debug Android build.

  Numbers and raw evidence are in [docs/TEST_REPORT.md](docs/TEST_REPORT.md).
- **Not verified here:**
  - Play by real children on a physical device.
  - How the sound actually sounds.

  See [docs/MANUAL_TEST.md](docs/MANUAL_TEST.md).
- **Needs you:** developer accounts, signing keys, a final bundle identifier and the store submission itself. See [docs/EXPORT.md](docs/EXPORT.md).

Known issues are listed, with priorities, in [docs/BUGS.md](docs/BUGS.md).

## How to play

- **Build.**
  - The tray on the right has four tabs: bodies, wheels, boosters and toppers.
  - Drag a sticker onto its snap circle on the car, or just tap it and it goes where it fits.
  - A sticker in the wrong place pops back.
  - Drag a part off the car to take it off, or onto the other wheel circle to move it.
  - The car needs a body and two wheels.
- **GO** starts the test drive. The car drives itself.
- **Boost:** tap the big round button once. The spring jumps, the rocket zooms forward, and the balloon floats up for a few seconds.
- **The run ends** at the flag, or when the car has been upside down for two seconds, is stuck, is out of fuel and stopped, or falls in the water. Try again (instant), or go back to the craft table.
- **Stars:**
  - one for finishing;
  - one for finishing with a quarter of the fuel left (lighter cars use less);
  - one for finishing within three tries on that course.

  Each course keeps its best.
- **Assist drive** (the shield on the craft table) keeps wobbly cars upright.
- **The scrapbook** (the heart) keeps five favourite cars. Tap one in the album to put it back on the table.
- **Settings** (behind a simple grown-ups question):
  - music and sound volumes;
  - "All sound off";
  - vibration;
  - reduce motion;
  - larger text;
  - reset progress.

## Run it

1. Install [Godot 4.7.x](https://godotengine.org/download) (standard build).
2. Open `project.godot` in the editor and press Play, or from a terminal:

```bash
godot --path .
```

## Tests

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

The second command exits non-zero if any test fails. The automated
play-through needs a display (use `xvfb-run` on a headless box):

```bash
tools/run_bot.sh bot_smoke.gd /tmp/wheels-shots 844x390
```

`tools/collect_evidence.sh` runs everything and refreshes `docs/evidence/`.
`tools/make_test_report.py` then rebuilds `docs/TEST_REPORT.md` from it.

## Project layout

```text
main.tscn               boot scene
scenes/                 home, courses, the craft table, the drive, the album
scripts/core/           boot, palette, content loading, the save model
scripts/game/           the car physics, the build rules, progress, the layouts
scripts/ui/             screens, the sticker parts and cars, the courses' art
kit/                    shared foundation: save file, audio, screen flow, clock, widgets, test tools
data/                   parts.json (15 stickers), tracks.json (4 courses), tuning.json
assets/                 fonts (OFL), synthesised audio, icons
tests/                  headless tests and play-test bot scenarios
tools/                  content and asset tools (track report, audio, icons, evidence, report)
docs/                   test report, device test plan, export steps, store listing, bugs
```

`scripts/game/car_sim.gd` is the whole physics:
- one rigid body, with wheels as circles pressing on the track;
- a fixed 1/120 s step, and no randomness.

`build.gd` holds the socket rules. The screens only draw them and feed them
touches, so the tests, the content report and the bots use exactly the
rules a child meets.

## Making courses and parts

- Courses are polylines in `data/tracks.json`, each with a reference car and when to tap its booster.
- Parts are in `data/parts.json`: sizes, masses, grip, speed and fuel.
- After a change, drive every car over every course again:

```bash
godot --headless --path . --script res://tools/track_report.gd
```

- Sound is rendered by `tools/make_audio.py`, and icons by `tools/make_icons.gd`.

## Browser preview

The playable page linked at the top is the game's real web export (Godot,
single-threaded, so it runs on plain static hosting) inside a phone-frame page.
It lives on the `gh-pages` branch and is served by GitHub Pages. To rebuild it:

```bash
tools/make_web_preview.sh /tmp/preview
```

Then commit the contents of that folder to `gh-pages`. Progress in the browser
is saved in the browser's own storage.

## Credits and licences

Game design, courses, code, art and audio in this repository are original to
this project. See [LICENSE.md](LICENSE.md) for terms and third-party notices:
the Godot Engine, and the Nunito and Fredoka fonts under the SIL Open Font
License. The design brief this was built from is kept as
[GAME_BLUEPRINT.md](GAME_BLUEPRINT.md).
