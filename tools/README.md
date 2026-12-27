# Tools

Probes, offline builders and the Card Lab. Commands are in [CLAUDE.md](../CLAUDE.md), "Running".
Art ownership and swapping a drawing: [art/README.md](art/README.md).

## Room probes

- rooms/dungeon_scenery_probe.gd (edge fog, gates and floor screenshots), rooms/glow_probe.gd (glow screenshots)

## Art builders, checks and probes

- art/build_glows.gd (the glow strips), art/README.md (swapping a drawing; claude_art.txt says whose each is;
  art_report.gd), rooms/inner_walls_probe.gd (inner walls and giant pillars), art/build_inner_walls.gd (the stand-in
  wall and pillar pieces),
- art/build_effect_strips.gd (the stand-in strips of the platform's effects), rooms/platform_fx_probe.gd (their
  screenshots: gathering, or `?part=casts`), art/art_report.gd (all art: missing / Claude / owner),
- art/new_pxo.gd (a new Pixelorama project from PNG frames, never over an existing file), art/check_sprite.gd (the
  check that ends every drawing: palette, size, light, side by side with the witch and Obi)

## `pixelorama_mcp/`, `cafe/`

- pixelorama_mcp/ (our locked-down connector that lets Claude draw in Pixelorama: extension, MCP server,
  `tests/security_check.mjs`; set-up steps in its README; ADR
  `claude-draws-in-pixelorama-only-through-our-locked-down-connector`), cafe/ (cafe_probe.gd: shop front screenshots,
  trays, two hands, shift clock)

## `card_lab/`

- card_lab/:
  - the Card Lab web page: every player card, read from data/cards through `import_cards.gd --export`, plus cards made
    in the browser and not saved yet, with a balance SCORE: a formula over what is written on the card, times prices
    set by sliders (`SETTINGS` in score.js; ADR card-lab-score-is-a-formula-over-the-card-s-own-text)
  - the separate "Test fights" column comes from a simplified copy of the combat rules and never changes SCORE
  - design.csv holds only what the game cannot: builds and roles
  - an Active checkbox right after the name, filter All / Active / Inactive, New card and Duplicate start inactive
  - serve.py runs it locally, where "Save to Godot" writes the .tres through the card importer
  - scripts/build_web.sh publishes a read-only copy at /spirit-bakery/cards/
  - ADR card-lab-reads-and-writes-the-game-s-card-files-directly

## Offline builders: character frames, music, sfx

- offline builders: art/character_frames/:
  - `build.sh <id>`: frames from hand-drawn Pixelorama projects, read only: a walking character's per-direction
    projects, or an enemy's one project with a tag per animation (idle / attack / hit / death, into `frames/` strips,
    the still `<id>.png` and `data/enemies/sprites/<id>_frames.tres`)
  - see its README
  - ADR `enemies-are-hand-drawn-frames-with-one-tag-per-animation`
- music/ (song stems, chart, jingles; Python stdlib, see its README), sfx/ (combat SFX, bone chime, level-up reveal,
  gathering, the bake)

## Placeholder icons and storyboards

- art/:
  - placeholder icons drawn by script: build_moon_glyph.gd (the card text's moon), build_jinx_wisp.gd (the jinxed
    pastry overlay), build_drink_icons.gd, build_ingredient_icons.gd (+ the substance eye frames),
  - build_status_icons.gd (the status badges, `assets/art/statuses/<id>.png`, a flat icon per status; moonlight keeps
    a plain orb), build_pastry_icons.gd, build_reveal_art.gd (card back, crystal ball, fog noise), shared painter
    icon_canvas.gd
  - storyboard/: the intro's placeholder pencil sketches, build.sh draws them with headless Chrome into
    assets/art/story/intro/, shown by Dialogic Background events

## Outside `tools/`: CI and the web shell

### `.github/workflows/`

- web-release.yml (builds the web zip: main, PRs into main), web-deploy.yml (Pages from main: main at the root, open
  PRs labelled `preview` at `/spirit-bakery/preview/<name>/`; ADR
  web-previews-of-branches-under-preview-on-github-pages)

### `web/`

- head_include.html: the mobile web page shell (synced into export_presets.cfg by scripts/sync_web_head.py)
