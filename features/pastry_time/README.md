# Pastry Time

Scene ids (`SceneRouter.SCENES`): `pastry_time`, `shift_results`.
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## What it owns

- Pastry Time, one bake at the cauldron per filled plan slot (PRD `pastry-time-heat-and-stir`, ADR
  `pastry-time-is-a-two-gauge-hold-per-plan-slot-baked-or-jinxed-with-no-clock`):

## Rules (`logic/`)

- node-free rules in `logic/` (`CauldronBake`: Heat and Stir levels, the charge ring and the jinx meter, `step(delta,
  presses, turns)` -> running / baked / jinxed; `StirTracker`: pointer positions into turns; `YieldCalculator` per
  slot; `NightShift.apply`, a jinxed slot into `GameState.jinxed_goods`)

## Scene and results

- the scene:
  - title, Obi's intro once per save, then per slot the recipe's icon / name / "N of M", ingredients dropping in, two
    `scenes/BakeGauge`s beside the big cauldron: space `pastry_press` pumps heat, holding the left button on the pot
    and circling stirs
  - touch: `scenes/FirePad` and `scenes/StirPad` (`BakeTouchPad`, each follows its own finger; the Stir pad counts the
    thumb's travel, not its angle, `PastryTimeSettings.stir_touch_circle_ratio`)
  - the ring, boil, ladle, jinx bleed and smoke on the `Cauldron`
  - no clock and no skipping
  - pause is the `GameMenu`, whose scene action abandons the shift
  - test API `KEY_INSTANT`, `KEY_INSTANT_JINXED`, static `auto_finish_status`, `skip_to_bakes`, `press`, `stir_turns`,
    `step_bake`, `hold_levels`
- and the results screen (one row per slot, Baked or Jinxed, jinxed rows wear the wisp; a celebration only with no
  jinxed slot)

## Tunables and tools

- tunables `data/night_shift/pastry_time_settings.tres`, each recipe's bake `RecipeData.bake`
- screenshots `tools/pastry/pastry_time_probe.gd`, sounds `tools/sfx/generate_bake_sfx.py`
