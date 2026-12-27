# Final balance pass (branch `slice-final-balance`)

One PR at the end of the 2026-12-24 Trello batch that holds every sim, bot run and retune the feature slices
left as placeholders (owner decision: "NO balancing / sims / retuning numbers in feature PRs ... all go into ONE
final PR"). Cards are not retuned (ADR `dungeon-balance-targets-a-first-boss-win-around-day-6`: "cards are
untouched"; cards are designed on the Card Lab page first). Balance numbers come from sims, never from test
assertions. Each part writes its own report in this folder with the exact commands and numbers.

## Targets and current numbers

- Enemy and star numbers are tuned by the route sim (ADR `dungeon-balance-targets-a-first-boss-win-around-day-6`:
  `day=N` gives the witch the stars a good player's Obols buy by day N, wells are fed, optionals skipped below half
  health) so a day-1 run clears about half the combat nodes and the Brood Queen falls in about a third of day-6 runs
  and half of day-7 runs (measured and accepted: 32% on day 6, 39% on day 7, 9% on day 5 against about 5%)
- cards are untouched.
- The bakery economy (recipe amounts and prices, Substance per fight role, gathering amounts by depth, guests,
  popularity gain, espresso prices, star prices) is tuned by the economy sim (`tests/support/economy_sim.gd`, ADR
  `the-bakery-economy-is-tuned-by-a-day-by-day-simulation-of-three-player-profiles`, report
  `docs/balance/economy.md`): days 1-8 for a struggling,
- an okay and a good player, dungeon run to cafe shift and morning purchases
- `data/balance/day_progress.tres` is the good player's measured stars, Obols, popularity and upgrades.

## Baseline (origin/main 44665d19, after PR #214)

- `tests/run_tests.sh` (fast, unit): 1018/1018 passing, 110 scripts, completion line present.
- Flaky `test_dialogue_manager.test_real_timeline_plays_and_can_be_skipped` fixed (see below).

### Flaky test fix

Cause: the `obi_defeat` timeline opens with a Join event; Dialogic loads Obi's portrait scene with
`ResourceLoader.load_threaded_request` and awaits frames until it is loaded. The test skipped after a fixed 10
frames; under load the join was still pending, `skip()` freed the layout, and the join resumed on freed nodes
(`Cannot call method 'set_meta' on a previously freed instance` in `subsystem_portraits.gd:172`, or a null
viewport in `fade_up_in_out.gd:6`). Reproduced with 8 parallel headless runs: 4 of 8 failed.

Fix: the test now waits (up to 10 s) for `Dialogic.Text.text_started`, i.e. the timeline's line is on screen, and
asserts it; after the skip it waits (up to 5 s) for `play()` to return instead of 5 fixed frames. Every earlier
assertion is kept, one is added. Proof: 16/16 passes in two rounds of 8 parallel runs (the condition that failed 4/8)
and 6/6 sequential `tests/run_tests.sh -gselect=test_dialogue_manager`.

## Plan

1. **Combat and rarity** (`combat.md`, done)
   - `run_combat_sim` (thinner 10-card starter deck, staggered enemy groups, Moonlight that survives a break,
     cap 10/15 check); refresh the stale ramp numbers in `features/combat/README.md`; check the
     `test_combat_balance` thresholds still derive from data.
   - `run_route_sim` for `day=1..8` (`pick=rarest optional=0.5`), parallel per day: target a day-1 run clearing about
     half the combat nodes, the boss falling in about a third of day-6 and half of day-7 runs; tune enemies,
     encounter ramp and star numbers only.
   - Rarity pity (`data/dungeon/reward_pool.tres`: `uncommon_base`, `uncommon_pity_step`, `rare_base`,
     `rare_pity_step`, ceilings): offers per run, rare share per room, offers until the first rare; level costs in
     `DungeonSettings` if rooms 1-2 give too few level-ups; the bone shop stock (base chances, no pity).
   - `run_fight_fit_report.gd`: does the 80 m `max_distance` warning ever fire.
2. **Economy** (`economy.md`, done: `tests/support/economy_sim.gd`, three profiles over days 1-8 on real runs; stars
   20 + 4, recipes re-priced, Substance per role 1 / 2 / 4 / 6, guests 5-18, espresso 5 / 8, Second Oven kept at 250,
   `day_progress.tres` measured; the Second Oven earns nothing yet, a design question for the owner)
   - An economy sim over days 1..8: gathering (`IngredientDrops`, depth table `ingredient_drop_settings.tres`,
     `rolls_per_spot`, Ghostwheat `gather_weight`), Substance per fight role, recipes known by day N, recipe amounts and
     prices (`walk_in_price`), `plan_slots`, Second Oven cost, Pastry Time jinx rates (`BakeBot`), jinx 70% / x2, cafe
     `cafe_shift_seconds` with arrivals, patience and guest mix, `serve_win_popularity` / `serve_fail_factor`,
     upgrade and star prices. Target: about 20 Obols from an okay day-1 run plus bake.
3. **Bots and sweep** (`sweep.md`, the playthroughs, soft-lock sweeps and screenshot sweep done; the Pastry Time and cafe
   bots live in the economy sim, `economy.md`)
   - A bake bot for Pastry Time (`tests/support/bake_bot.gd`: jinx rate and seconds per recipe, the 20-30 s
     three-slot shift target).
   - A cafe shift bot (what a 120 s shift can serve against the guest numbers).
   - `test_no_soft_lock` through Brood Sac and Brood Queen spawns, `test_full_loop_*`, `test_shop_front_soak`
     reaching sleep; the full suite once before merging.
   - Placeholders by feel are listed, not tuned (touch aim offsets, sleep ring, UI timings).
