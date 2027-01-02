# Pastry Time

Scene ids (`SceneRouter.SCENES`): `pastry_time`, `shift_results`.
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## Pastry Time

- There is one bake at the cauldron per filled plan slot (PRD `pastry-time-heat-and-stir`, ADR
  `pastry-time-is-a-two-gauge-hold-per-plan-slot-baked-or-jinxed-with-no-clock`).

## Rules (`logic/`, node-free)

- `CauldronBake` holds the Heat and Stir levels, the charge ring and the jinx meter.
- Its `step(delta, presses, turns)` returns running, baked or jinxed.
- `StirTracker` turns pointer positions into turns.
- `YieldCalculator` works per slot.
- `NightShift.apply` puts a jinxed slot into `GameState.jinxed_goods`.

## The scene

- It shows the title and, once per save, Obi's intro.
- Each slot then shows the recipe's icon, name and "N of M", with ingredients dropping in.
- Two `scenes/BakeGauge`s stand beside the big cauldron. Gauges and touch pads are drawn with `PixelBatch` (`core/ui/UI_SET.md`): green is the zone, red jinxes.
- Space (`pastry_press`) pumps heat.
- Holding the left button on the pot and circling stirs.
- On touch, `scenes/FirePad` and `scenes/StirPad` (`BakeTouchPad`) each follow their own finger.
- The Stir pad counts the thumb's travel, not its angle (`PastryTimeSettings.stir_touch_circle_ratio`).
- The ring, boil, ladle, jinx bleed and smoke show on the `Cauldron`.
- There is no clock and no skipping.
- Pause is the `GameMenu`, whose scene action abandons the shift.
- The test API is `KEY_INSTANT`, `KEY_INSTANT_JINXED`, the static `auto_finish_status`, `skip_to_bakes`, `press`,
  `stir_turns`, `step_bake` and `hold_levels`.

## Results screen

- It has one row per slot, Baked or Jinxed.
- Jinxed rows wear the wisp.
- There is a celebration only with no jinxed slot.

## Tunables and tools

- The tunables are `data/night_shift/pastry_time_settings.tres`.
- Each recipe's bake is `RecipeData.bake`.
- `tools/pastry/pastry_time_probe.gd` takes screenshots.
- `tools/sfx/generate_bake_sfx.py` generates the sounds.
