# Tools

Probes, offline builders and the Card Lab. Commands are in [CLAUDE.md](../CLAUDE.md), "Running".
Art ownership and swapping a drawing: [art/README.md](art/README.md).

## Speed: `perf/`

- `perf/web_bench.mjs` measures the web build in headless Chrome on the real GPU, scene by scene: frame time, scripts,
  drawing, the graphics chip, and what each "switch" of `perf/switches.json` (a light, a fog, all enemies...) costs. Its
  header explains the options, the columns and how to add a switch or a scene.
- `perf/explore_bench.tscn` is the older benchmark of the desktop build (it opens a window).

## Room probes

- `rooms/dungeon_scenery_probe.gd` takes screenshots of the dungeon look: `?part=biomes&level=` 1, 2, 4, 6 or 7 (exploring
  and both fight views, with draw calls), `?part=boss`, `edge`, `gates` and more (listed in its header).
- `rooms/abyss_look_probe.gd` takes screenshots of the abyss round the rooms.
- `rooms/glow_probe.gd` takes glow screenshots.
- `rooms/build_round_arena.gd` writes the boss's round floor (`round_arena.tscn`) for a radius.
- `rooms/build_sections.py` wrote the starter sections and recipes. Do not rerun it: it overwrites them.
- `rooms/inner_walls_probe.gd` takes screenshots of low walls and giant columns, see-through ones too.
- `rooms/generation_report.gd` prints how rooms are generated and how often each walk-in find fits.
- `rooms/gathering_report.gd` counts what the gathering spots give, per level and per run, by rarity.
- `rooms/infection_report.tscn` counts the parasite's eyes a room shows, per level; `rooms/parasite_eye_probe.gd` takes
  screenshots of them (`?level=` 1 to 7), open and closed.
- `rooms/platform_fx_probe.gd` takes screenshots of the platform's effects: gathering, or casts with `?part=casts`.

## Art builders and checks

- `art/README.md` explains how to swap a drawing.
- `art/claude_art.txt` says whose each drawing is.
- `art/art_report.gd` reports all art as missing, Claude's or the owner's.
- `art/build_glows.gd` builds the glow strips.
- `art/build_effect_strips.gd` builds the stand-in strips of the platform's effects.
- `art/scenery/` draws the dungeon's scenery, clean and infected, one builder per biome; `art/check_scenery.gd` checks it and
  `art/install_locked.sh` installs it (how: `art/README.md`).
- `art/new_pxo.gd` makes a new Pixelorama project from PNG frames, never over an existing file.
- `ui_set/bake.sh` draws the pixel-art UI set and bakes it into the project theme (`core/ui/UI_SET.md`).
- `art/check_sprite.gd` is the check that ends every drawing: palette, size, light, and side by side with the witch
  and Obi.

## `pixelorama_mcp/`

- It is our locked-down connector that lets Claude draw in Pixelorama: an extension and an MCP server.
- `tests/security_check.mjs` in that folder is its security check.
- `install.sh` in that folder sets it up on a new computer; the clicks left to do are in its README.
- ADR `claude-draws-in-pixelorama-only-through-our-locked-down-connector`.

## `cafe/`

- `cafe_probe.gd` takes shop front screenshots: trays, two hands and the shift clock.

## `card_lab/`

### The page

- The Card Lab is a web page showing every player card, read from `data/cards` through `import_cards.gd --export`.
- It also shows cards made in the browser and not saved yet.
- An Active checkbox sits right after the name.
- The filter is All / Active / Inactive.
- New card and Duplicate start inactive.
- `design.csv` holds only what the game cannot: builds and roles.
- ADR `card-lab-reads-and-writes-the-game-s-card-files-directly`.

### SCORE

- The balance SCORE is a formula over what is written on the card, times prices set by sliders.
- The sliders are `SETTINGS` in `score.js`.
- The separate "Test fights" column comes from a simplified copy of the combat rules and never changes SCORE.
- ADR `card-lab-score-is-a-formula-over-the-card-s-own-text`.

### Running and publishing

- `serve.py` runs the page locally, where "Save to Godot" writes the `.tres` through the card importer.
- `scripts/build_web.sh` publishes a read-only copy at `/spirit-bakery/cards/`.

## Offline builders: character frames, music, sfx

- `art/character_frames/build.sh <id>` builds frames from hand-drawn Pixelorama projects, which it only reads.
- A walking character has one project per direction.
- An enemy has one project with a tag per animation: idle, attack, hit and death.
- An enemy build writes `frames/` strips, the still `<id>.png` and `data/enemies/sprites/<id>_frames.tres`.
- See [art/character_frames/README.md](art/character_frames/README.md) (ADR
  `enemies-are-hand-drawn-frames-with-one-tag-per-animation`).
- `music/` builds song stems, the chart and jingles with the Python stdlib; see its README.
- `sfx/` generates the combat SFX, bone chime, level-up reveal, gathering and bake sounds and the boss's placeholder scream.

## Placeholder icons and storyboards

- Scripts in `art/` draw the placeholder icons, with `icon_canvas.gd` as the shared painter.
- `build_moon_glyph.gd` draws the card text's moon.
- `build_jinx_wisp.gd` draws the jinxed pastry overlay.
- `build_drink_icons.gd` draws the drink icons.
- `build_ingredient_icons.gd` draws the ingredient icons and the substance eye frames.
- `build_status_icons.gd` draws the status badges, `assets/art/statuses/<id>.png`, one flat icon per status.
- The moonlight badge keeps a plain orb.
- `build_pastry_icons.gd` draws the pastry icons.
- `build_reveal_art.gd` draws the card backs, the sparkle and what the crystal ball's shader needs (palette colours, stars, mist noise).
- `art/storyboard/build.sh` draws the intro's placeholder pencil sketches with headless Chrome.
- The sketches go into `assets/art/story/intro/` and are shown by Dialogic Background events.

## Outside `tools/`: CI and the web shell

### `.github/workflows/`

- `web-release.yml` builds the web zip for main and for PRs into main.
- `web-deploy.yml` deploys Pages from main, with main at the root.
- It publishes open PRs labelled `preview` at `/spirit-bakery/preview/<name>/` (ADR
  `web-previews-of-branches-under-preview-on-github-pages`).

### `web/`

- `head_include.html` is the mobile web page shell.
- `scripts/sync_web_head.py` syncs it into `export_presets.cfg`.
