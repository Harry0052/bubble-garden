# Known issues and open risks

Priorities: **P0** blocks release, **P1** should be resolved before a public
launch, **P2** is polish. Nothing here is hidden behind a passing test.

## P0

None known.

## P1

| # | Issue | Why it matters | What to do |
|---|---|---|---|
| 1 | Never played by a child. | The blueprint's top risks are too many visual effects, board deadlocks, relying on colour alone, and hidden resource maths. There is no flashing, boards reshuffle for free, every colour has a shape, and petal counts and the wallet are shown as numbers. But only scripted taps have tested this. | Run `docs/MANUAL_TEST.md` with real children (with their grown-ups). |
| 2 | Early flowers can bloom very quickly. | A fresh 3-colour board often has big groups. The content report shows Candy Daisy blooming in 3 taps with a greedy tapper, while later flowers take up to 35. That's calm, but may feel too quick at first. | Watch the manual test; raise `need` in `data/garden.json` if it feels too fast (the report checks every flower after a change). |
| 3 | Audio has not been listened to by a person. | All sounds and the music are synthesised by code and checked only numerically. | Listen on a phone speaker and headphones; tune `tools/make_audio.py`. |
| 4 | Bundle identifier is a placeholder (`com.harry0052.bubblegarden`). | It cannot be changed after the first store upload. | Decide the final id before uploading. |
| 5 | Only a debug-signed APK was built. | Store builds need a release keystore, and iOS needs a Mac with Xcode. | Follow `docs/EXPORT.md`. |
| 6 | Kids-category compliance is not certified. | There are no ads, analytics, network use, links or purchases, and settings are behind a grown-ups gate. Apple's Kids category and Google's Designed for Families each have their own review. | Answer the store questionnaires from `docs/STORE_LISTING.md`. |

## P2

| # | Issue | Notes |
|---|---|---|
| 7 | The daily picture uses the device's own date. | Changing the clock changes the day's colour. It is non-competitive and only adds a stamp, so nothing is gained by it. |
| 8 | "Two garden backgrounds" in the blueprint became three, one per garden. | Each has its own sky, ground and path colours. |
| 9 | There is no on-screen debug overlay for state transitions (blueprint G0). | Transitions are logged (`App.state_log`) and checked by the flow test instead. |
| 10 | Drawings (bubbles, flowers) are not checked by the text audit. | Only labels and buttons are audited for size and contrast. Shape marks are checked for 3:1 contrast against their bubbles by a test. |
| 11 | "Larger text" applies from the next screen, not instantly. | A toast says so. |
| 12 | English only. | All text is in `data/garden.json` or the screen scripts. |
| 13 | The grown-ups gate is a times-table question. | It's a common pattern, but not proof of age. It guards only the settings. |
