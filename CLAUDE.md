# Spirit Bakery: project guide

Godot 4.7 / GDScript prototype. Design: `SDDs/1_First Prototype Technical Design Document.md`.
General Godot rules: `.claude/CLAUDE.md`; process and git workflow: `.claude/rules/project.md`.
Decisions are ADRs in `docs/adr/` (run `arkouda list -l`); the prototype scope is `docs/prd/first-prototype.md`.

## Layout

```text
addons/            Dialogic 2 (alpha-20), GUT 9.7.1 (vendored, do not edit)
core/autoload/     event_bus.gd, game_state.gd, scene_router.gd
core/ui/           ArtView (placeholder-or-texture visual), CardView, DeckPicker
core/data_types/   CardData, CardEffect, Targeting, EnemyData, EnemyActionData, EncounterData,
                   IngredientData, IngredientAmount, RecipeData, NewGameConfig, CombatRequest, CombatResult
features/<name>/   main_menu, intro, bakery, dungeon (+ perks/), combat (scenes/ logic/ effects/ statuses/ debug/), dialogue
data/              designer content, one .tres per card / enemy / action / encounter / recipe / ingredient
tests/             unit/ (pure rules), integration/ (scenes driven through SceneRouter), support/
docs/              adr/, prd/
```

## Rules

- A feature may use `core/` and `data/` only. Cross-feature communication goes through `GameState` (persistent data),
  `SceneRouter` (scene switches with payloads) and `EventBus` (signals). Narrative goes through `DialogueManager.play(&"name")`.
- Never load another feature's `.tscn`; route by id: `SceneRouter.goto(&"combat", payload)`. Called scenes (combat, perks)
  finish with `SceneRouter.return_to_caller(result)`. Scenes get their payload in `receive_payload(payload)` before `_ready`.
- Content is data: add a card / enemy / encounter / recipe by adding a `.tres`. A new kind of effect is one new script in
  `features/combat/effects/` extending `CardEffect`. Never mutate a shared Resource at runtime.
- Combat rules are node-free `RefCounted` classes in `features/combat/logic/`; they resolve instantly and record events that
  the scene plays back as animations.
- Typed GDScript, `class_name` for shared types, snake_case files, past-tense signals. Untyped declarations warn.

## Running

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
$GODOT --headless --path . --import      # once per fresh worktree, and after adding class_name scripts
tests/run_tests.sh                        # all GUT tests headless (non-zero exit on failure or script errors)
tests/run_tests.sh -gselect=test_combat   # a subset
$GODOT --path .                           # play; Main menu > "Combat Test (debug)" opens the combat test scene
```
