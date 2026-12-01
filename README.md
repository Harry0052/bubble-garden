# Bubble Garden

**[Play it in your browser](https://harry0052.github.io/bubble-garden/)**: on a computer it runs inside a phone frame (use the mouse as a finger); on a phone it opens full screen. No install, nothing to sign up for.


An original, calm matching game for young children, for phones, built with
**Godot 4.7** and GDScript.

Drag a seed packet onto the soil, then tap the little plant to feed it. On
the bubble board, tap a group of three or more bubbles of the same colour.
They pop softly into colour drops that float up into the flower. Every time
one of its petal meters fills, a new petal appears at once.

Each colour also has its own shape (hearts, drops, stars, suns and leaves),
so the game never relies on colour alone. A group that's too small just
wiggles, and nothing is used up. If no group of three is left, the bubbles
shuffle themselves for free. There are no timers, no lives and no losing.

There are ten flowers to discover in three tiny gardens: the Meadow Patch,
the Pond Corner and the Moon Terrace. A picture album keeps every bloom, and
a daily picture (today's colour) adds a stamp, just for fun.

Portrait only, and fully offline. There are no accounts, ads, analytics,
purchases, links or chat. The settings sit behind a grown-ups gate.

| Bubble Garden | Plant a seed | Pop bubble groups | Every drop grows a petal | Watch it bloom | Three tiny gardens | A picture album | Calm and cosy |
|---|---|---|---|---|---|---|---|
| ![](store/screenshots/01_bubble_garden.png) | ![](store/screenshots/02_plant_a_seed.png) | ![](store/screenshots/03_pop_bubble_groups.png) | ![](store/screenshots/04_every_drop_grows_a_petal.png) | ![](store/screenshots/05_watch_it_bloom.png) | ![](store/screenshots/06_three_tiny_gardens.png) | ![](store/screenshots/07_a_picture_album.png) | ![](store/screenshots/08_calm_and_cosy.png) |

## Status

Release candidate for a first small launch. What that means precisely:

- **Verified here:**
  - Automated tests of the rules:
    - a cluster counts each cell once;
    - boards with no match reshuffle with nothing lost;
    - every colour has its own shape;
    - the background stops when paused, in the background, or with reduce motion;
    - growth is saved at once;
    - there is no timed pressure anywhere;
    - petals, blooms, gardens, the daily picture, save repair, random stress.
  - A content report that grows every flower on its own garden's board.
  - An automated play-through with real touch input, at four portrait screen sizes, with larger text and on a simulated notched phone. It covers:
    - a seed dragged onto the soil;
    - a group too small, and groups popped until a petal grows;
    - the app sent to the background;
    - pause;
    - the bloom card;
    - a seed tapped into place;
    - the album;
    - the grown-ups gate, and "All sound off".

    On every child-facing screen it checks that no text is smaller than 16 px, that all text has enough contrast, that every button is at least 48 px, and that nothing leads outside the game.
  - A 20-minute random-input soak.
  - A debug Android build.

  Numbers and raw evidence are in [docs/TEST_REPORT.md](docs/TEST_REPORT.md).
- **Not verified here:**
  - Play by real children on a physical phone or tablet.
  - How the sound actually sounds.

  See [docs/MANUAL_TEST.md](docs/MANUAL_TEST.md).
- **Needs you:** developer accounts, signing keys, a final bundle identifier and the store submission itself. See [docs/EXPORT.md](docs/EXPORT.md).

Known issues are listed, with priorities, in [docs/BUGS.md](docs/BUGS.md).

## How to play

- **Plant.** Drag a seed packet from the tray onto an empty patch of soil, or tap a packet and it goes in the first empty patch.
- **Feed.** Tap a growing plant to open its bubble board.
  - Tap a group of three or more same-coloured bubbles that touch up, down, left or right.
  - Their drops fill the flower's petal meters, one colour at a time. The name shows how many petals have grown.
  - Drops the flower can't use wait in the wallet (counted under the flower) for the next plant.
- **Bloom.** When every petal has grown, the flower blooms and joins the album.
  - It stays in the garden until you choose to plant something new there.
  - When every patch in a garden has bloomed, the next garden opens.
- **The daily picture.** Pop thirty bubbles of today's colour for a stamp in the album. It changes each day, and there are no streaks to keep.
- **Settings** (behind a simple grown-ups question):
  - music and sound volumes;
  - "All sound off";
  - vibration;
  - reduce motion, which stills all background motion;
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
tools/run_bot.sh bot_smoke.gd /tmp/garden-shots 390x844
```

`tools/collect_evidence.sh` runs everything and refreshes `docs/evidence/`.
`tools/make_test_report.py` then rebuilds `docs/TEST_REPORT.md` from it.

## Project layout

```text
main.tscn               boot scene
scenes/                 home, the garden, the bubble board, the album
scripts/core/           boot, palette, content loading, the save model
scripts/game/           the bubble board (clusters, refill, reshuffle), the gardens and plants, the ambient clock
scripts/ui/             screens and the drawings (bubbles with shapes, drops, flowers, seed packets)
kit/                    shared foundation: save file, audio, screen flow, clock, widgets, test tools
data/                   garden.json (colours and shapes, flowers, gardens, board size, tuning)
assets/                 fonts (OFL), synthesised audio, icons
tests/                  headless tests and play-test bot scenarios
tools/                  content and asset tools (garden report, audio, icons, evidence, report)
docs/                   test report, device test plan, export steps, store listing, bugs
```

`scripts/game/` holds every rule with no nodes. The screens only draw it and
feed it taps, so the tests, the content report and the bots use exactly the
rules a child meets.

## Making flowers

- Flowers are lists of petal colours in `data/garden.json`. Each petal needs 6 drops.
- After a change, grow every flower on its own garden's board again:

```bash
godot --headless --path . --script res://tools/garden_report.gd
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

Game design, flowers, code, art and audio in this repository are original to
this project. See [LICENSE.md](LICENSE.md) for terms and third-party notices:
the Godot Engine, and the Nunito and Quicksand fonts under the SIL Open Font
License. The design brief this was built from is kept as
[GAME_BLUEPRINT.md](GAME_BLUEPRINT.md).
