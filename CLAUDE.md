# Spirit Bakery: project guide

Godot 4.7 / GDScript prototype. Design: `SDDs/1_First Prototype Technical Design Document.md`.
General Godot rules: `.claude/CLAUDE.md`; process and git workflow: `.claude/rules/project.md`.
Decisions are ADRs in `docs/adr/` (run `arkouda list -l`); the prototype scope is `docs/prd/first-prototype.md`.

## Read before you change

- **Before changing a feature, read its README.** Feature detail goes in that README; this file is edited only when a
  rule, a command or the folder layout changes.
- `core/`: [core/README.md](core/README.md). `data/`: [data/README.md](data/README.md). `tools/`: [tools/README.md](tools/README.md).
- The day loop, currencies, stars, rarity, Moonlight: [docs/game-loop.md](docs/game-loop.md).
- Combat rules or cards: [features/combat/README.md](features/combat/README.md) and [data/README.md](data/README.md).
- Dungeon rooms, map, fights in the world: [features/dungeon/README.md](features/dungeon/README.md).
- A room section: [data/dungeon/sections/README.md](data/dungeon/sections/README.md). A story beat: [data/story/README.md](data/story/README.md).
- A drawing: [tools/art/README.md](tools/art/README.md). Balance numbers: [docs/balance/README.md](docs/balance/README.md).

## Layout

| Folder | What it is | Detail |
| --- | --- | --- |
| `addons/` | Dialogic 2 (alpha-20), GUT 9.7.1 (vendored, do not edit); `card_importer` (ours: CSV -> `data/cards`) | |
| `core/autoload/` | EventBus, GameState, SceneRouter, InputMode, PlayerSettings, StoryDirector, HomeMusic | [core](core/README.md) |
| `core/settings/`, `core/save/` | Player settings file; the save game | [core](core/README.md) |
| `core/onboarding/`, `core/narrative/` | What each onboarding teaches; story beat selection | [core](core/README.md) |
| `core/day/`, `core/familiars/` | Node-free rules of the bakery day and of the familiar stars | [core](core/README.md) |
| `core/debug/` | The debug menu's contract with live play | [core](core/README.md) |
| `core/world/` | Shared 2.5D room pieces (witch, Obi, cameras, walls, billboards, glows) | [core](core/README.md) |
| `core/ui/` | Shared UI: game menu, card view, HUD pieces, boot screen, touch | [core](core/README.md) |
| `core/data_types/` | The `Resource` classes | [core](core/README.md) |
| `features/<name>/` | One folder per module (table below) | its `README.md` |
| `data/` | Designer content, one `.tres` per item; `data/cards/*.tres` are the only source of every card | [data](data/README.md) |
| `tools/` | Probes, offline builders, Card Lab, the Pixelorama connector | [tools](tools/README.md) |
| `tests/` | `unit/` (pure rules), `integration/` (scenes through SceneRouter), `support/` (test kits and sims: combat_sim, combat_run_sim, route_sim, economy_sim with its bake_bot) | |
| `.github/workflows/`, `web/` | Web build and Pages deploy; the mobile web page shell | [tools](tools/README.md) |
| `docs/` | `adr/`, `prd/`, `balance/`, `game-loop.md` | |

## Feature modules

| Folder | Scene ids (`SceneRouter.SCENES`) | What it owns |
| --- | --- | --- |
| [`features/main_menu`](features/main_menu/README.md) | `main_menu` | Continue, New Game, Grimoire, Settings, Quit, the Debug button |
| [`features/debug_menu`](features/debug_menu/README.md) | `debug_menu` | Tabs that change `GameState` or the live run (a new area adds a tab) |
| [`features/grimoire`](features/grimoire/README.md) | `grimoire` | The read-only card browser |
| [`features/intro`](features/intro/README.md) | `intro` | The intro timeline, then the bakery |
| [`features/first_pastry_story`](features/first_pastry_story/README.md) | `first_pastry_story` | The once-per-save storyboard after the first Pastry Time |
| [`features/bakery`](features/bakery/README.md) | `bakery` | The walkable hut and the spell book (bake plan, familiars, upgrades, hexes) |
| [`features/shop_front`](features/shop_front/README.md) | `shop_front` | The live cafe shift and the espresso mini game |
| [`features/pastry_time`](features/pastry_time/README.md) | `pastry_time`, `shift_results` | The bake at the cauldron and its results |
| [`features/dungeon`](features/dungeon/README.md) | `dungeon`, `prologue` | The run: map, stitched rooms, gathering, perks, rewards, resume |
| [`features/combat`](features/combat/README.md) | `combat`, `combat_test` | The node-free combat engine, its scene, the Oni familiar (Combat Test only) |
| [`features/dialogue`](features/dialogue/README.md) | (none) | `DialogueManager` over Dialogic: timelines, characters, portraits |

## Game loop

Detail: [docs/game-loop.md](docs/game-loop.md).

1. Main menu > prologue (New Game, every time; nothing persistent changes) > intro > bakery.
2. Door > dungeon: gather ingredients, fight with a deck, take a perk per room, beat the boss.
3. Summary > bakery: the cauldron opens the spell book's bake plan > Pastry Time > results.
4. Shop front: one live cafe session a day pays Obols and changes popularity.
5. Go to sleep > next morning. Each day has one expedition and one bake; only sleeping unlocks both.
6. A lost or abandoned run goes home; what was gathered or won is kept.
7. Obols buy bakery upgrades and familiar stars; Substance is only for recipes.

## Readability (every platform)

Text and card size are the one exception to "desktop unchanged" (ADR `readability-bigger-text-and-cards-on-every-platform`):
fonts and sizes come from one place, `TextStyle` (`data/ui/text_style.tres`: Alegreya, seven roles small / body / button /
heading / title / banner / huge, an overall scale; ADR `text-style-is-one-resource-baked-into-the-project-theme`). Edit it in
`tools/text_style/text_style.tscn` (Inspector of the root node, live preview); saving that scene bakes it into
`data/ui/base_theme.tres` (project `gui/theme/custom`), the spell book theme and the Dialogic style (without the editor:
`-s res://tools/text_style/bake.gd`). Never type a font or size into a scene or script: a Label takes the theme type variation
`TextHeading` / `TextSmallItalic` / `TextBodyBold`..., a Button `ButtonSmall`..., drawn text `TextStyle.px(role)`, 3D text is a
`WorldText`; no `LabelSettings` (`test_text_style` checks). `CardView.SIZE` is 252x350 (use the constant, never literals), reward and bone shop cards are drawn at 1.15x (`DeckPicker.card_scale`, `DeckPicker.wrap_scaled`), the raised
hand card and the touch-selected card zoom 1.25. The touch tooltip bubble hides on scene change, menu open / close, any
key, and when its source control is hidden or freed (`InputMode.hide_tooltip()`); native hover tooltips are off in touch mode.

## Screen shapes

The view is at least 1920x1080 and expands to the screen's shape (`window/stretch/aspect="expand"`, no black bars, ADR
`the-game-fills-any-screen-shape-stretch-aspect-expand-with-anchored-layouts`): anchor every `Control` to an edge or the centre, never place it for exactly 1920x1080, and read the size with
`get_visible_rect()`. Check a new screen with `tools/web_shots/run.mjs` at 1920x1080, 2400x1080 and 1440x1080.

## Touch mode (mobile web)

Phones and tablets play in touch mode (`InputMode.is_touch()`, ADR `touch-mode-for-mobile-web`); mouse and keyboard
play must stay unchanged, so every touch behaviour is gated on it. Hover is a long press (a `touch_long_pressed(at)`
method, else the control's tooltip text), key-only actions get a `TouchActionButton` in a `TouchOnly` container, and
text naming a key or a click gets a `TouchText` child. Try it on a desktop with `$GODOT --always-on-top --path . -- --touch` (the mouse
acts as a finger) or the web build with `?touch=1`. Tunables: `data/ui/touch_settings.tres`. Phones draw at most 2 pixels
per point (`MAX_PIXEL_RATIO` in `web/head_include.html`), with no dungeon glow and a slower cauldron; `?perf=1` (or
`-- --perf`) shows a speed readout (`PerfOverlay`; ADR `phones-draw-at-two-pixels-per-point-without-the-dungeon-glow`).

## Rules

- Before drawing or changing any sprite (by hand, by script or in Pixelorama) load both skills, `spirit-bakery-art` (ours:
  rules, sizes, places, the final check) and `pixelorama-skills` (general craft); where they disagree, ours wins. Skip the
  setup page of `pixelorama-skills` (`references/setup.md`) and never install or run the connector it names,
  abidoo22/Pixelorama-MCP: it lets a web page run code on the computer. The only connector is `tools/pixelorama_mcp`.
- One colour palette (owner rule): every art asset uses only the colours of
  `concept_art/color_palette/spirit-bakery.gpl` (10 ramps of 4). A script that draws art takes its colours by name
  through `tools/art/art_palette.gd`, never from a typed value; `tools/art/art_report.gd` warns about a drawing outside
  it. Never write over a drawing that is not yours: `tools/art/README.md` (ADR
  `art-ownership-is-a-list-of-fingerprints-of-the-files-claude-drew`). Art made before the rule is brought to the
  palette when it is next redrawn.
- Dungeon art (ADR `dungeon-art-on-the-platform-is-flat-unlit-pixel-sprites-in-the-3d-world`; the game stays 2.5D): what
  is on the platform (floor, walls, gates, props, gathering spots, characters) is a flat, unlit pixel sprite placed in
  the 3D world, never a 2D scene or TileMap. Light is painted in from the top left; no mirroring of a sprite once each
  side is drawn; glows are `GlowSprite`s: Moonlight yellow for lanterns, candles, open gates, the campfire and the
  pentagram once the boss is beaten, Obi blue for soul flames and mushrooms, green for the cauldron, red for nothing
  (ADR `glows-are-stepped-additive-sprites-that-skip-shielded-drawings`; a new character sets `glow_proof`); never tint
  a character to fit a room. Every door stands on the far wall and faces the camera (ADR
  `dungeon-doors-stand-on-the-far-wall-and-face-the-camera`; `SectionLint`, `RoomPlanCheck` and `RoomLayoutCheck` reject
  any other). Exempt until a later pass: the abyss background, the cliff under the floor, the edge fog, the fight mist,
  the specks and all lights.
- Colour rule (ADR `red-marks-the-parasite-and-danger-green-is-the-brew-purple-and-white-are-the-witch-s`): red (the palette's
  "Parasite red") is the parasite and danger: jinx, Substance, Spore, Poison, a meter's bad range; attack cards share the ramp.
  Green is every cauldron's brew and a meter's good zone, and not a bad colour. Purple and white are the witch's, her magic
  included. Never blend or overlay red on green (it goes brown): keep hard edges.
- Icons, not names (SDD `7_remove_orders_cafe_from_day_one`): ingredients, pastries and drinks show their `ItemIcon` (from the data resource) with a small "xN" / "+N"; the name lives only in the tooltip (hover, long press in touch mode). A gathering spot shows no icon or amount (what you get is shown by the ingredients flying into the bag).
- A feature may use `core/` and `data/` only. Cross-feature communication goes through `GameState` (persistent data),
  `SceneRouter` (scene switches with payloads) and `EventBus` (signals). Narrative is data: a host announces a moment with `await StoryDirector.fire(StoryTriggers.X,
  context)` and never names a timeline; which lines play (conditions, slots, once-only) is a `StoryBeat` `.tres` in
  `data/story` (ADR `story-beats-selected-from-data-by-a-story-director`). A new kind of moment is a new trigger in
  `StoryTriggers`; only the intro scene plays its own timeline through `DialogueManager`.
- Never load another feature's `.tscn`; route by id: `SceneRouter.goto(&"combat", payload)`. Called scenes (combat, perks)
  finish with `SceneRouter.return_to_caller(result)`. Scenes get their payload in `receive_payload(payload)` before `_ready`.
- Content is data: add a card / enemy / encounter / recipe by adding a `.tres`. Cards from a CSV go through the card
  importer (editor: Project > Tools > Import Cards from CSV; Claude: the `import-cards` skill), never hand-written. A new kind of effect is one new script in
  `features/combat/effects/` extending `CardEffect`. Never mutate a shared Resource at runtime.
- Combat rules are node-free `RefCounted` classes in `features/combat/logic/`; they resolve instantly and record events that
  the scene plays back as animations.
- Onboarding follows mechanics (owner rule, ADR `onboarding-is-tagged-with-the-mechanics-it-teaches-from-one-catalogue`):
  a change to an onboarded mechanic updates every onboarding tagged with its id in the same PR (Obi's lines and their
  timelines, tour steps, ghost-hand demos, reveals, tooltips that explain the rule); the onboarding of a removed mechanic
  is removed. Look the id up first: `$GODOT --headless --path . res://tools/onboarding/report.tscn`. New onboarding is
  tagged (`StoryBeat.teaches` or `story_only`, `TourSteps.teaches`, or an `OnboardingEntry` in
  `data/onboarding/catalogue.tres` plus a `# Onboarding: <id>` marker in its script); the catalogue lists every
  onboarded mechanic with its owner paths, kept current. `test_onboarding_catalogue` checks the tags, paths and markers.
- Autosave moments call `SaveGame.save_now(reason)` (a no-op unless the live scene registered with `SaveScenes`); bump `SaveFile.SAVE_VERSION`
  when the saved shape changes.
- A new screen joins the lists of `BootWarmUp` (`core/ui/boot_notice/`); an effect first drawn in the middle of play joins
  `RoomWorld.warm_up_effects` or `LevelReveal.warm_up` (dungeon README, "First-use warm-up").
- Cards: `data/cards/*.tres` are the only source (no card CSV is kept); an inactive card (`CardData.active`) never reaches
  players.
- Typed GDScript, `class_name` for shared types, snake_case files, past-tense signals. Untyped declarations warn.

## Running

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
# Claude runs Godot invisibly, every time (rule in .claude/CLAUDE.md): screenshots go through tools/web_shots/ (web build in headless Chrome)
tools/web_shots/build.sh . <out> && node tools/web_shots/run.mjs <out> <probe.gd> <png prefix> [1920x1080] [?touch=1]
$GODOT --headless --path . --import      # TWICE on a fresh worktree (the first run empties Dialogic's
                                          # [dialogic] directories in project.godot, the second restores them;
                                          # never commit the emptied section), and after adding class_name scripts
tests/run_tests.sh                        # fast (default): unit tests only, ~10 s; run this while working
tests/run_tests.sh full                   # everything incl. tests/integration (scenes, playthroughs, sims), up to ~9 min;
                                          # once before merging a PR that changes code, scenes or shared contracts;
                                          # content only (recipes, cards, numbers, text): the fast suite is enough; art only: no suite
tests/run_tests.sh -gselect=test_combat   # a subset, searched in unit and integration
tests/run_tests.sh -gselect=test_full_loop   # whole-game playthroughs (also test_no_soft_lock)
tests/run_tests.sh -gselect=test_room_layouts   # every room of the map through the layout checker (tools/rooms/shoot_room.tscn photographs one)
$GODOT --headless --path . -s tests/support/run_route_sim.gd -- 100 pick=rarest optional=0.5 day=6   # difficulty yardstick: full runs on the real map, greedy bot, the stars of day N (day=1..8, one process per day in parallel; stars=id:rank,...; no day = Obi's Heart only; parallel by seed offset, then `-- merge <outputs>`, see the script header)
$GODOT --headless --path . -s tests/support/run_economy_sim.gd -- 8 0 profiles=good runs_out=/tmp/runs_good.json   # economy sim: campaigns of days 1-8 per profile (`-- bakes` alone: jinx rate and seconds per recipe; one process per profile and seed offset, then `-- merge <outputs>`; `runs_in=<saved runs>` replays the bakery only in seconds, `force=<upgrade>` A/Bs an upgrade; see the script header)
$GODOT --headless --path . -s tests/support/run_combat_sim.gd -- 100 300   # combat balance sim: bots x fights (default fight mite_pair, the first ramp fight)
$GODOT --always-on-top --path . res://tools/perf/explore_bench.tscn -- 8 abyss_edge_room prologue_room   # windowed exploring benchmark (frame times, hitches, jerk)
$GODOT --headless --path . -s addons/card_importer/import_cards.gd -- cards.csv   # card import dry run (--apply, --catalog, --export=cards.json)
scripts/build_desktop.sh                  # macOS (universal) and Windows (x86_64) zips into ../spirit-bakery-builds, tagged; one only: `build_desktop.sh macos`. Needs both platforms' export templates; not signed with a developer certificate
python3 tools/card_lab/serve.py           # Card Lab connected to this project: edit cards in the browser, Save to Godot writes the .tres
python3 tools/music/build_song.py         # rebuild the night shift song stems, chart and jingles (see tools/music/README.md)
$GODOT --always-on-top --path . -- --save                  # play with saving on (editor-build runs never save without it); Main menu > Debug > Combat tab > "Combat Test" opens the combat test scene (pick encounter, deck, seed, health)
```

## Tests never pin designer data

Rules are tested on in-memory fixtures (`tests/support/combat_test_kit.gd`, recipes built in the test), never on
`data/` values. Tests that read `data/` check only invariants that survive any tuning (loads, non-empty, unique ids,
references resolve, every card/action plays cleanly) and derive expected counts from the data itself; scene tests
pass their own `CombatSettings` (`CombatScene.KEY_SETTINGS`). Balance numbers come from the sims, not assertions.

## Playthrough tests

`tests/support/playthrough_test.gd` (`PlaythroughTest`, extends `RoutedTest`) walks real scenes through the router. They
test the flow (drops, rewards, perks, bakery, night shift, locks), not balance: `fight_node` forces each fight's result
with the combat scene's `finish()`, so tuning cards, decks or enemies never breaks them. The run is reseeded
(`WINNING_SEED`, any value) so rewards are deterministic. Real fights are still played by `test_no_soft_lock` (bots and
random legal actions for several seeds, must always reach the bakery) and the combat scene tests.

## When a design change breaks a test

Tests protect rules, not past designs. A change that deliberately alters a rule (combat links, turn flow, mana, yields,
grading) updates or deletes the tests that encoded the old rule in the same change; do not bend the design to keep an
old test green. A test that fails because it read a value from `data/` is a broken test: make it derive the expectation
from the data or delete it. Keep tests for rules still in flux few and broad (one per rule, numbers from the settings
resource); add detailed cases once a rule settles.

## GodotPrompter

Before building a new Godot system (not for work inside a system the project already has), check whether a matching
`godot-prompter:*` skill exists and use it; this applies to subagents too.
