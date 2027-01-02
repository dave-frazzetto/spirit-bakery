---
type: Architecture Decision Record
title: The bakery economy is tuned by a day-by-day simulation of three player profiles
description: tests/support/economy_sim.gd plays days 1-8 on the real maps (dungeon run, haul by depth, best plan, Pastry Time bot, cafe bot, morning purchases) for struggling, okay and good players; recipes, prices, Substance per role, gathering amounts, guests, popularity gain, espresso prices, star base price and the Second Oven are set from it; day_progress.tres follows the good profile
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-25T04:13:32Z
status: stable
lifecycle: accepted
deciders: []
---

# The bakery economy is tuned by a day-by-day simulation of three player profiles

## Status

Accepted

> Amended 2026-12-25 (ADR `pastry-time-is-a-two-gauge-hold-per-plan-slot-baked-or-jinxed-with-no-clock`): the Pastry Time step is no longer a press spread through
> `TimingBar`. `tests/support/bake_bot.gd` (`BakeBot`) plays the real `CauldronBake` of each planned recipe with the
> profile's hands (reaction delay, press jitter, stir speed error, aim point and spread), so the jinx rates come from
> the recipes' own numbers; `run_economy_sim.gd -- bakes` measures them alone. Fresh campaigns, against the timing bar
> replayed on the same dungeon runs, earn 29% / 20% / 9% less over 8 days (struggling / okay / good) and still meet every
> target: an okay day 1 earns a median of 31 Obols (34 with the bar; the target is at least about 20) and the good
> player's stars stay on `day_progress.tres`. So no recipe amount, price or other tuned value changed.

## Context

Recipe amounts and prices, Substance per fight, gathering amounts, cafe guests and the star and upgrade prices were
placeholders from the feature slices (ADRs `ingredients-have-a-rarity-and-gathering-spots-roll-them-by-room-depth`,
`the-bake-plan-is-recipe-slots-with-counts`, `familiar-stars-are-a-capped-point-currency-bought-with-obols`). The
Trello card "Balance amounts and prices of pastries" asks for:
- day 1: the first star and the first hex cost 20, and an okay first run plus bake earns at least about 20;
- afterwards, income follows the rising prices, so a good day buys about one thing;
- deeper runs find rarer ingredients and pricier recipes.

The combat balance (ADR `dungeon-balance-targets-a-first-boss-win-around-day-6`) assumed a schedule of stars per day
in `data/balance/day_progress.tres` that nothing measured.

## Decision

- `tests/support/economy_sim.gd` (`EconomySim`, runner `run_economy_sim.gd`) plays campaigns of days 1-8 for three
  player profiles: struggling, okay and good. They differ by the share of turns played by the random bot, the
  optional fights taken, the Pastry Time press spread and their cafe speed. A day runs through:
  - morning purchases with the real prices: stars, hexes, visible upgrades; the cheapest by price x weight is bought
    when affordable, otherwise the player saves;
  - a real dungeon run (`RouteSim.play_run`, new `mistake_chance`, 0 by default);
  - the haul by room depth (`IngredientDrops`), with Substance per role;
  - the best legal bake plan (checked through `BakePlanner`);
  - Pastry Time through `TimingBar` and `YieldCalculator`;
  - a 120 s cafe bot over the real `CafeSession`;
  - spoilage and composting.
- Dungeon runs are saved (`runs_out`) and replayed (`runs_in`), so bakery knobs are tuned in seconds on the same rooms.
- Its tests are invariants only: it runs, it is deterministic for a seed, Obols never go negative, and a plan never
  uses missing ingredients.
- Tuned from it (numbers in `docs/balance/economy.md`):
  - Obi's stars cost 20 + 4 per star;
  - recipe amounts are per pastry, in multiples that fit 3-unit spots; prices are 2 / 4 / 5 / 8 / 14;
  - Substance per enemy is optional 1, guard 2, miniboss 4, boss 6;
  - shallow spots give only 3s;
  - cafe guests go from 5 to 18 with popularity, and each serve gives +3 popularity;
  - espresso costs 5 / 8;
  - the Second Oven keeps its 250 (it earns nothing in the sim; its price waits for the owner's decision on what it is for);
  - not modelled: the forced first Moonlight offer of a new save (see the report's limits).
- `data/balance/day_progress.tres` is the good profile's measured medians: stars on the day's run, Obols left,
  popularity, and the Espresso Machine from day 7. A cafe or price change re-runs the sim and rewrites it, then the
  route sim checks the days whose stars moved.

> Amended 2027-01-02 by ADR `every-monster-drops-its-own-ingredient-and-substance-is-no-longer-an-item`: the haul counts the drops of each won
> fight instead of Substance per role. The sim was not run again; its numbers are from before.

## Consequences

- The economy and the combat schedule now agree: a good player buys 0 / 1 / 3 / 4 / 6 / 8 / 9 / 10 stars on days
  1-8, the schedule the combat targets were tuned for.
- Struggling players fall behind (about 6 stars by day 8), and okay players reach about 8.
- Measured design gap: the Second Oven earns nothing, because guests and Substance limit a day, not recipe slots.
  It stays on sale at 150 until the owner gives it a purpose.
- Limits: hexes cost Obols but their combat effect is not modelled. The cafe bot's shop positions are constants in
  the sim. Pastry Time bars are untouched.
- Recipes stay plain data: a new ingredient for a recipe is a `.tres` edit plus a seconds-long replay.
