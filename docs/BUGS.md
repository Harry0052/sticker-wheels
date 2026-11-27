# Known issues and open risks

Priorities: **P0** blocks release, **P1** should be resolved before a public
launch, **P2** is polish. Nothing here is hidden behind a passing test.

## P0

None known.

## P1

| # | Issue | Why it matters | What to do |
|---|---|---|---|
| 1 | Never played by a child. | The blueprint's top risks are chaotic rigs, small sockets, physics variability and tedious rebuilds. The physics is deterministic, the snap circles are 76 px or more, and retry keeps the car. Kids may still find some cars flip too easily, or too rarely. | Run `docs/MANUAL_TEST.md` with real children (with their grown-ups). Tune `data/tuning.json`; `tools/track_report.gd` checks every course after a change. |
| 2 | The physics is a toy model, tuned by simulation only. | Cars carry their weight low, and grip is limited to the wheel's share of the weight, so knocks don't launch cars. It feels calm in automated runs, but nobody has judged it by hand. | Watch the manual test; adjust `low_weight`, `grip_load` and the spring settings. |
| 3 | Audio has not been listened to by a person. | All sounds and the music are synthesised by code and checked only numerically. | Listen on a phone speaker and headphones; tune `tools/make_audio.py`. |
| 4 | Bundle identifier is a placeholder (`com.harry0052.stickerwheels`). | It cannot be changed after the first store upload. | Decide the final id before uploading. |
| 5 | Only a debug-signed APK was built. | Store builds need a release keystore, and iOS needs a Mac with Xcode. | Follow `docs/EXPORT.md`. |
| 6 | Kids-category compliance is not certified. | There are no ads, analytics, network use, links or purchases, and settings are behind a grown-ups gate. Apple's Kids category and Google's Designed for Families each have their own review. | Answer the store questionnaires from `docs/STORE_LISTING.md`. |

## P2

| # | Issue | Notes |
|---|---|---|
| 7 | The "few tries" star counts tries on a course since it was last chosen or finished. | Leaving a course and coming back starts the count again. That's deliberate: replaying later can still earn the star. |
| 8 | Toppers are decoration only. | They add no weight; the blueprint's 15 parts include three for fun. |
| 9 | Tab buttons on the craft table are pictures only (shirt, wheel, arrow, star). | Each has a tooltip name. Children learn them by tapping. |
| 10 | There is no on-screen debug overlay for state transitions (blueprint G0). | Transitions are logged (`App.state_log`) and checked by the flow test instead. |
| 11 | Car and course drawings are not checked by the text audit. | Only labels and buttons are audited for size and contrast. |
| 12 | "Larger text" applies from the next screen, not instantly. | A toast says so. |
| 13 | English only. | All text is in data or the screen scripts. |
| 14 | The grown-ups gate is a times-table question. | It's a common pattern, but not proof of age. It guards only the settings. |
