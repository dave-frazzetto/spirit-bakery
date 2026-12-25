# Economy balance (Trello "Balance amounts and prices of pastries", section 8)

Part 2 of the final balance pass (see `README.md`). The bakery economy (recipes, prices, Substance, gathering,
cafe guests, popularity, star and upgrade prices) is tuned with a sim that plays whole campaigns of days 1-8. Cards
and enemies are not changed here. ADR: `the-bakery-economy-is-tuned-by-a-day-by-day-simulation-of-three-player-profiles`.

> After this report (2026-12-25) the recipes became simpler and appear once the pantry covers one pastry (ADR
> `a-recipe-appears-once-the-pantry-covers-one-pastry-and-recipes-take-one-ingredient-besides-substance`).
> The recipe amounts and the "recipes known" numbers below are from before; the sim was not re-run.

## The sim

`tests/support/economy_sim.gd` (`EconomySim`) and its runner `tests/support/run_economy_sim.gd`. A campaign is one
`GameState`-like ledger (Obols, popularity, stars bought, hexes, upgrades, pantry, discovered ingredients) played
day by day:

1. **Morning purchases.** A simple policy: the cheapest thing by price x weight is wanted next (upgrade x0.6, they
   last; star x1.0; hex x2.0, at most 3 per campaign). It is bought when affordable; otherwise the player saves for
   it. Stars use the real rising price (`StarChartData.star_price`, cap 60% of the chart's ranks). Hexes use
   `HexSettings`. Upgrades go through `UpgradeShop.visible_upgrades`. A spell book tab cannot be bought from before
   its reveal day (`BakerySettings`).
2. **Dungeon run** on the real generated map. This is `RouteSim.play_run`, with the stars bought so far in the
   real `star_buy_order`. Optionals are taken at the profile's chance, and wells are fed. `RouteSim.mistake_chance`
   is new: on a seeded roll, each turn is played by the random bot instead of the greedy one. It is 0 for the route
   sim, so the route sim is unchanged.
3. **Haul.** Each room the witch cleared gives all its gathering spots. For each spot, `IngredientDrops.roll_spot`
   rolls one kind and a multiple of 3 units by the room's depth. The room she died in gives half of its spots. The
   abyss edge's recipe supply always comes. Each won enemy gives Substance by its role (`IngredientDrops.substance_for`).
   Recipes unlock as in the game: once the pantry covers one pastry.
4. **Bake plan.** An exhaustive search over the known recipes and the plan's slots (3, plus 1 with the Second Oven).
   It maximises the worth of the pastries the cafe can sell (about `guests_for(popularity)` + 2), priciest first.
   Every plan is checked against the real `BakePlanner`. Then the leftovers spoil, and Substance is kept.
5. **Pastry Time.** `BakeBot` (`tests/support/bake_bot.gd`) plays the real `CauldronBake` of each slot's recipe with
   the profile's hands: it sees the gauges late (reaction), presses early or late (jitter), stirs a little off speed
   and aims at a point of each zone that wanders. The slot comes out baked or jinxed, through `YieldCalculator`. Jinxed
   pastries form their own stack, as in the game. (The tables under "Results" predate this: they were run with the
   timing bar and its bonuses; see "Pastry Time heat and stir" below.)
6. **Cafe shift.** A bot plays the real `CafeSession` for 120 s:
   - it uses both hands, pastries first, and serves the oldest bubble;
   - walking is measured on the shop's real distances (counter, machine, sink and chairs), at 5.5 m/s with a 1.35
     detour factor;
   - with the Espresso Machine it brews drinks, taking `brew_seconds` per drink;
   - a jinxed pastry is served only when nothing else fits. It is hated 70% of the time and loved 30% (double price).
   Popularity, Obols and the failed bubbles come from the session's own events.
7. **Sleep.** Unsold pastries go to the compost.

Profiles (`EconomySim.profiles()`):

| profile | turn played by the random bot | optional fights taken | at the cauldron: reaction, press jitter, stir speed error | step overhead in the cafe | seconds per espresso |
|---|---|---|---|---|---|
| struggling | 60% | 25% | 0.4 s, 0.13 s, 25% | 1.2 s | 24 |
| okay | 30% | 50% | 0.3 s, 0.1 s, 20% | 0.7 s | 17 |
| good | 0% | 50% | 0.2 s, 0.05 s, 10% | 0.35 s | 12 |

A random-bot share of 0.6 drops the rooms cleared on day 1 from 3.1 to about 2.5 per run, which matches "dies
early". The good player is the route sim's greedy bot, so its stars and day-6 to day-8 results are the ones the combat
balance (`combat.md`) is measured on.

Tests (invariants only, no data values pinned):
- `tests/unit/test_economy_sim_rules.gd`: on fixtures, the best plan is legal and uses only owned ingredients, the
  bake bot bakes a lazy bake and jinxes as its hands get worse, and the cafe bot's shift ends.
- `tests/integration/test_economy_sim.gd`: on the real data,
  - a short campaign runs;
  - Obols never go negative;
  - no plan is illegal;
  - the same seed gives the same campaign;
  - a replay from saved runs equals the original.

## Commands

All headless, one process per profile and seed range, in parallel (about 15-20 min for 8 campaigns of 8 days; the
dungeon runs take almost all of it):

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
for p in struggling okay good; do for o in 0 8; do
  $GODOT --headless --path . -s tests/support/run_economy_sim.gd -- 8 $o profiles=$p runs_out=/tmp/runs_${p}_$o.json > /tmp/eco_${p}_$o.txt &
done; done; wait
$GODOT --headless --path . -s tests/support/run_economy_sim.gd -- merge /tmp/eco_*.txt
# bakery-only replay on the saved runs (about 4 s): tune recipes, prices, guests without replaying fights
$GODOT --headless --path . -s tests/support/run_economy_sim.gd -- 16 0 runs_in=$(ls /tmp/runs_*.json | tr '\n' ',')
# A/B an upgrade: owned for free from day 1
$GODOT --headless --path . -s tests/support/run_economy_sim.gd -- 16 0 runs_in=... force=coffee_machine
# combat check of a day's stars (from combat.md)
$GODOT --headless --path . -s tests/support/run_route_sim.gd -- 50 0 pick=rarest optional=0.5 day=3
```

In replay mode the stars are those of the saved runs. The fights are not replayed, so a change that buys stars at
other times is fully measured only by a fresh run.

## What changed

| knob | before | after | why |
|---|---|---|---|
| Obi's star price (`obi_star_chart.tres`) | 10 + 5 per star | **20 + 4** per star | Trello: the first star costs 20. With a step of 4, the good player's measured stars land on the combat schedule (0 / 1 / 3 / 4 / 6 / 8 / 9 / 10); a step of 5 gave 8 stars on day 7 and 3 gave 11 (the cap) on day 8 |
| Plain Bun | 2 Ghostwheat + 1 Substance, 2 | **3** Ghostwheat + 1 Substance, 2 | one spot (3 units) makes one bun; the first room's supply bakes exactly one |
| Bat-wing Biscuits | 2 Bat Wings + 1 Cobweb Sugar + 1 Substance, 3 | **3** + **2** + 1, **4** | worth more than a bun |
| Toad-eye Tart | 2 Toad Eyes + 1 Larva Milk + 2 Substance, 6 | **3** + **2** + 2, **8** | the rare ingredient (Toad Eyes) pays |
| Substance Souffle | 1 Ghostwheat + 1 Cobweb Sugar + 4 Substance, 7 | **2** + **2** + 4, **5** | at 7 it took all the Substance and beat every recipe; it is now the way to use spare Substance |
| Dream Cake | 1 Cursed Wisps + 1 Glowing Mushroom + 2 Ghostwheat + 3 Substance, 12 | **2** + **2** + **3** + 3, **14** | exotic ingredients from deep rooms: the priciest pastry |
| Substance per enemy by role | optional 1, guard 2, miniboss 3, boss 5 (defaults) | optional 1, guard 2, miniboss **4**, boss **6** (written in `ingredient_drop_settings.tres`) | a miniboss den is worth its risk |
| Spot amounts by level (3 / 6 / 9 weights) | L2 3:1, L3 2:1, L4 2:2:1, L5+ 1.5:2:1 | L2 **3 only**, L3 **3:1**, L4 2:**1.5:0.5**, L5+ unchanged | the shallow rooms gave far more than the cafe could sell (it all spoiled); deep rooms still give 6s and 9s |
| Cafe guests (`customers_per_session_base` / `_max`) | 6 / 14 | **5 / 18** | the guest cap binds income on most days; a smaller start makes popularity matter, a higher cap lets deep, rich runs sell |
| `serve_win_popularity` | 4 | **3** | popularity reaches 100 on day 5 rather than day 3 |
| Espresso single / double price | 3 / 5 | **5 / 8** | at 3 / 5 a 15-20 s brew earned less than serving pastries (the machine lost money in the A/B); at 5 / 8 it pays |
| Second Oven cost | 250 | 250 (unchanged) | it earns nothing yet (see below); a price change waits for the owner's decision on what the oven is for. A first draft lowered it to 150, reverted after review: a cheaper useless upgrade only takes Obols from the stars |
| `data/balance/day_progress.tres` | an estimate | the good player's **measured** medians (stars on the day's run, Obols left, popularity, the Espresso Machine from day 7) | the route sim's `day=N` and the debug Jump to day now match the economy |

Unchanged: the hex prices (20 + 10, the first hex already costs 20), every ingredient rarity weight, the Espresso
Machine (80) and the Fridge (300), cards and enemies.

Recipe data stays easy to change. Each recipe is one `.tres` with its ingredients and price. The sim reads the live
recipe book, so if the Substance Souffle later needs a new rare ingredient, that is a recipe edit, a new
`IngredientData` in `ingredient_drop_settings.tres`'s list, and one bakery replay (seconds) to check its price.

## Results (after, 16 campaigns per profile, seeds 0-15, 8 days)

"stars" is the number of stars on that day's run, after the morning's purchases. "bought / spent" counts the things
bought that morning and the Obols spent. "Obols at night" is the balance after the cafe.


### struggling

| day | income mean (p25 / med / p75) | rooms cleared | Substance | units gathered | spoiled | baked | sold (drinks) | popularity | bought / spent | stars | hexes | Obols at night | upgrades owned | boss won |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 27.5 ( 22 /  26 /  33) | 2.6/7 | 8.6 | 26.2 | 12.2 | 6.2 | 5.1 (0.0) | 25 | 0.00 / 0.0 | 0.0 | 0.0 | 28 | - | 0% |
| 2 | 19.8 ( 15 /  23 /  25) | 2.1/7 | 7.1 | 20.4 | 8.8 | 5.3 | 5.1 (0.0) | 40 | 0.94 / 19.0 | 0.9 | 0.0 | 28 | - | 0% |
| 3 | 29.8 ( 24 /  28 /  33) | 2.4/7 | 7.0 | 25.7 | 10.3 | 6.6 | 6.6 (0.0) | 60 | 0.75 / 17.8 | 1.7 | 0.0 | 40 | - | 0% |
| 4 | 22.5 ( 15 /  23 /  26) | 2.2/7 | 7.7 | 21.9 | 9.4 | 5.2 | 4.9 (0.0) | 72 | 0.94 / 25.2 | 2.6 | 0.0 | 38 | - | 0% |
| 5 | 36.1 ( 27 /  33 /  45) | 2.7/7 | 8.6 | 29.1 | 10.7 | 7.4 | 7.2 (0.0) | 90 | 0.69 / 20.8 | 3.3 | 0.0 | 53 | - | 0% |
| 6 | 41.6 ( 27 /  39 /  51) | 2.9/7 | 10.1 | 34.7 | 10.8 | 9.6 | 9.3 (0.0) | 98 | 0.94 / 31.0 | 4.2 | 0.0 | 64 | - | 0% |
| 7 | 26.9 ( 21 /  28 /  32) | 2.4/7 | 8.1 | 23.8 | 9.7 | 6.3 | 6.2 (0.0) | 100 | 1.38 / 45.8 | 5.3 | 0.3 | 45 | - | 0% |
| 8 | 32.0 ( 21 /  30 /  35) | 2.7/7 | 9.8 | 27.0 | 11.2 | 5.6 | 5.4 (0.0) | 100 | 0.88 / 29.8 | 5.9 | 0.6 | 47 | - | 0% |

### okay

| day | income mean (p25 / med / p75) | rooms cleared | Substance | units gathered | spoiled | baked | sold (drinks) | popularity | bought / spent | stars | hexes | Obols at night | upgrades owned | boss won |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 29.0 ( 22 /  27 /  34) | 3.0/7 | 12.8 | 31.9 | 15.1 | 6.8 | 5.3 (0.0) | 26 | 0.00 / 0.0 | 0.0 | 0.0 | 29 | - | 0% |
| 2 | 33.0 ( 27 /  30 /  34) | 2.9/7 | 11.8 | 33.4 | 16.1 | 7.7 | 6.8 (0.0) | 46 | 0.94 / 19.0 | 0.9 | 0.0 | 43 | - | 0% |
| 3 | 40.9 ( 27 /  38 /  48) | 3.1/7 | 13.0 | 37.7 | 13.7 | 9.9 | 8.4 (0.0) | 71 | 1.31 / 32.2 | 2.2 | 0.0 | 52 | - | 0% |
| 4 | 53.9 ( 42 /  56 /  63) | 3.6/7 | 15.8 | 42.0 | 17.6 | 9.1 | 8.8 (0.0) | 91 | 1.19 / 35.8 | 3.4 | 0.0 | 70 | - | 0% |
| 5 | 63.9 ( 45 /  63 /  75) | 3.8/7 | 18.9 | 46.7 | 15.6 | 11.8 | 11.1 (0.0) | 100 | 1.62 / 53.0 | 4.9 | 0.2 | 81 | - | 0% |
| 6 | 61.1 ( 48 /  69 /  81) | 3.9/7 | 22.0 | 50.2 | 17.3 | 12.6 | 12.0 (0.0) | 100 | 1.88 / 64.2 | 6.2 | 0.8 | 78 | - | 0% |
| 7 | 57.7 ( 36 /  48 /  74) | 3.6/7 | 18.5 | 43.1 | 16.1 | 11.7 | 11.2 (0.0) | 100 | 1.31 / 54.0 | 7.3 | 0.9 | 81 | - | 0% |
| 8 | 57.2 ( 44 /  56 /  69) | 3.8/7 | 21.8 | 46.5 | 18.0 | 9.7 | 9.0 (0.9) | 100 | 0.81 / 43.2 | 7.9 | 1.0 | 95 | coffee_machine 19% | 0% |

### good

| day | income mean (p25 / med / p75) | rooms cleared | Substance | units gathered | spoiled | baked | sold (drinks) | popularity | bought / spent | stars | hexes | Obols at night | upgrades owned | boss won |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 36.8 ( 24 /  27 /  45) | 3.1/7 | 14.6 | 35.4 | 15.4 | 7.8 | 5.6 (0.0) | 26 | 0.00 / 0.0 | 0.0 | 0.0 | 37 | - | 0% |
| 2 | 54.8 ( 36 /  44 /  58) | 4.1/7 | 21.1 | 57.0 | 26.5 | 11.2 | 7.8 (0.0) | 49 | 1.31 / 27.5 | 1.3 | 0.0 | 64 | - | 0% |
| 3 | 57.6 ( 41 /  57 /  65) | 3.9/7 | 20.1 | 52.1 | 20.6 | 12.6 | 9.8 (0.0) | 79 | 1.75 / 49.0 | 3.1 | 0.0 | 73 | - | 0% |
| 4 | 79.6 ( 59 /  87 /  93) | 4.3/7 | 25.9 | 55.9 | 22.8 | 12.2 | 11.2 (0.0) | 99 | 1.62 / 52.2 | 4.6 | 0.1 | 100 | - | 0% |
| 5 | 93.1 ( 72 / 102 / 110) | 5.1/7 | 34.6 | 73.1 | 25.8 | 15.4 | 12.7 (0.0) | 100 | 2.25 / 77.8 | 6.2 | 0.7 | 115 | - | 12% |
| 6 | 104.8 ( 54 / 113 / 156) | 5.1/7 | 38.4 | 72.6 | 29.5 | 14.3 | 13.1 (1.4) | 100 | 1.75 / 82.0 | 7.5 | 0.9 | 138 | coffee_machine 25% | 25% |
| 7 | 85.8 ( 69 /  81 /  91) | 4.9/7 | 37.9 | 69.4 | 26.6 | 15.7 | 13.3 (4.4) | 100 | 1.94 / 109.6 | 8.8 | 1.1 | 114 | coffee_machine 75% | 19% |
| 8 | 115.9 ( 87 / 112 / 143) | 5.7/7 | 48.6 | 81.6 | 32.7 | 16.6 | 14.9 (4.9) | 100 | 1.38 / 75.8 | 9.7 | 1.4 | 154 | coffee_machine 81%, second_oven 6% | 38% |

### Re-run with the Second Oven back at 250 (after review)

The same command (8 + 8 campaigns per profile, seed offsets 0 and 8). The struggling profile is identical (it never
reached the oven). Good player, mean income days 1-8: 37.9 / 54.8 / 57.5 / 80.7 / 93.8 / 98.0 / 85.8 / 117.2
(medians 35 / 44 / 57 / 87 / 102 / 96 / 81 / 112); stars (mean) 0.0 / 1.3 / 3.1 / 4.7 / 6.3 / 7.6 / 8.6 / 9.6; the
oven is never bought; boss won 0 / 0 / 0 / 0 / 19 / 19 / 25 / 38%. Okay player: 27.4 / 33.5 / 40.9 / 53.9 / 64.1 /
61.9 / 57.7 / 57.2. Every change is within the noise of 16 campaigns, so `day_progress.tres` (0 / 1 / 3 / 4 / 6 / 8 /
9 / 10 stars) is kept.

### Targets

- **Day 1**: the first star and the first hex cost 20.
  - The median day-1 income is 26 for a struggling player, 27 for an okay one and 27 for a good one.
  - p75 is 33 / 34 / 45, and the mean for a good player is 37.
  - So an okay first run and bake buys one thing on the morning of day 2 (target ≥ ~20 met), and a very good one
    earns about twice that.
- **Afterwards: about one thing per good day.**
  - Purchases per morning are about 0.7-1.4 for a struggling player, 0.8-1.9 for an okay one and 1.3-2.3 for a good
    one; good mornings often add a hex to a star.
  - Prices rise with income: the n-th star costs 20 + 4(n-1), so stars 8-10 cost 48-56.
  - A good player's income grows from 37 to about 110 by day 8 and keeps about one star a day: 0 / 1 / 3 / 4 / 6 /
    8 / 9 / 10.
- **Deeper runs earn more.**
  - Income follows the rooms cleared. Per day, 2.1-2.9 rooms gives 20-42, 2.9-3.9 gives 29-64, and 3.9-5.7 gives
    37-116.
  - Deep rooms give 6s and 9s and exotic ingredients: the good player knows the Dream Cake in 88-94% of campaigns by
    day 6-8, against 19-31% for the struggling one.
  - Plan worth goes from 14 (struggling) to 62 (good).

### Before vs after

"Before" means the original data, replayed on the same saved runs: the same rooms and fights, with the old haul,
recipes, prices, guests and star price. Replays cannot re-fight with different stars, so this compares the bakery
only.

| profile | data | day 1 | day 2 | day 3 | day 4 | day 5 | day 6 | day 7 | day 8 |
|---|---|---|---|---|---|---|---|---|---|
| struggling | before income | 34.6 | 28.6 | 30.2 | 27.9 | 39.4 | 41.0 | 33.2 | 41.8 |
| struggling | after income | 27.5 | 19.8 | 29.8 | 22.5 | 36.1 | 41.6 | 26.9 | 32.0 |
| struggling | before stars (end of day) | 0.0 | 2.1 | 3.2 | 4.1 | 5.1 | 6.2 | 6.9 | 7.4 |
| struggling | after stars (end of day) | 0.0 | 0.9 | 1.7 | 2.6 | 3.3 | 4.2 | 5.3 | 5.9 |
| okay | before income | 37.9 | 41.4 | 43.2 | 67.8 | 63.5 | 70.6 | 54.2 | 65.9 |
| okay | after income | 29.0 | 33.0 | 40.9 | 53.9 | 63.9 | 61.1 | 57.7 | 57.2 |
| okay | before stars (end of day) | 0.0 | 2.1 | 3.8 | 5.2 | 6.8 | 7.6 | 8.2 | 8.8 |
| okay | after stars (end of day) | 0.0 | 0.9 | 2.2 | 3.4 | 4.9 | 6.2 | 7.3 | 7.9 |
| good | before income | 42.5 | 61.2 | 68.2 | 99.9 | 96.6 | 117.0 | 82.6 | 112.4 |
| good | after income | 36.8 | 54.8 | 57.6 | 79.6 | 93.1 | 104.8 | 85.8 | 115.9 |
| good | before stars (end of day) | 0.0 | 2.2 | 4.7 | 6.2 | 7.7 | 8.8 | 10.2 | 10.9 |
| good | after stars (end of day) | 0.0 | 1.3 | 3.1 | 4.6 | 6.2 | 7.5 | 8.8 | 9.7 |

Before, the first star cost 10, so every profile had about 2 stars after day 2. A struggling player kept pace with a
good one on stars, and income was flat from day 1 (more guests at low popularity, and popularity full by day 3).
After, a struggling player ends day 8 with about 6 stars, an okay one with 8 and a good one with 10. Income rises
with depth and popularity. The good player buys the stars the combat balance assumes.

### Upgrade A/B (bakery replay, upgrade owned from day 1, mean income per day 1-8)

| profile | none | Espresso Machine | Second Oven | Fridge |
|---|---|---|---|---|
| struggling | 28 20 30 23 36 42 27 32 | 31 32 39 35 45 45 43 48 | 25 20 30 23 37 41 27 33 | 28 29 29 33 42 45 34 43 |
| okay | 29 33 41 54 64 61 58 57 | 42 50 56 68 65 63 60 69 | 28 33 40 55 59 66 56 58 | 29 42 42 69 71 89 79 74 |
| good | 37 55 58 80 93 105 86 116 | 47 79 84 100 109 121 95 112 | 34 52 53 79 94 96 81 109 | 37 58 69 90 119 135 102 120 |

- **Espresso Machine (80)**: +10 to +25 a day, and it pays back within a week. At the old drink prices (3 / 5) it
  was a loss: each brew took the time of two pastry deliveries.
- **Fridge (300)**: +0 to +30 a day, growing as the hauls grow. Today about 10-30 units spoil each day.
- **Second Oven (250)**: **earns nothing** (−5 to +5, noise). The guests and the Substance limit a day, never the
  number of recipe slots: 3 slots already cover every guest. Design question for the owner: give the oven a reason
  (more guests, a bigger plan only for pastries kept with the Fridge, a fourth recipe with its own demand), or take
  it off sale.

## Combat check of the new schedule (route sim, `pick=rarest optional=0.5`)

Only day 3's stars moved against the schedule the combat pass tuned for (2 to 3). Days 6-8 measure 8 / 9 / 10 stars,
exactly the values `combat.md` used.

| day | stars | runs | combat-node share | ≥ half cleared | boss won | source |
|---|---|---|---|---|---|---|
| 3 | 3 | 100 | 56% | 80% | 1% | this pass |
| 6 | 8 | n/a | n/a | n/a | 32% | `combat.md` |
| 7 | 9 | n/a | n/a | n/a | 39% | `combat.md` |
| 8 | 10 | n/a | n/a | n/a | 41% | `combat.md` |

Before the star step was fixed at 4, a step-5 schedule (6 / 8 / 9 stars on days 6 / 7 / 8) measured boss wins of
10% / 31% / 37% on 100 runs each. The step-4 schedule restores the stars the combat targets were tuned for.

Inside the economy sim, which counts each campaign's real stars, the good player beats the boss in 25% / 19% / 38%
of runs on days 6 / 7 / 8 (16 runs each, noisy).

## Pastry Time heat and stir (SDD 14, re-run 2026-12-25)

The bar and its Good / Perfect bonuses are gone, so a shift yields the planned pastries only. Fresh campaigns, 16 per
profile (seeds 0-15, days 1-8), with no recipe price or amount changed.

| profile | day 1 income mean / median | day 8 income mean | stars days 1-8 | day 8 boss won |
|---|---|---|---|---|
| struggling | 25 / 22 | 29 | 0.0 0.8 1.5 2.4 3.2 4.1 4.9 5.4 | 0% |
| okay | 34 / 31 | 69 | 0.0 1.2 2.4 3.5 5.0 6.1 7.2 7.6 | 0% |
| good | 39 / 40 | 121 | 0.0 1.4 3.5 5.1 6.6 8.1 9.4 10.1 | 25% |

The day-1 target (about 20 Obols for an okay first run and bake) still holds, so nothing was re-tuned and
`day_progress.tres` is kept. Three-slot shifts take the bot 12 to 21 s of baking.

One bake alone (`run_economy_sim.gd -- bakes 2000`): share jinxed, and seconds of a clean bake.

| recipe | struggling | okay | good |
|---|---|---|---|
| Plain Bun | 0.1%, 4.9 s | 0%, 4.7 s | 0%, 4.5 s |
| Bat-wing Biscuits | 0.5%, 4.8 s | 0.2%, 4.6 s | 0%, 4.4 s |
| Larva Milk Custard | 6.1%, 7.7 s | 2.1%, 7.3 s | 0%, 6.6 s |
| Substance Souffle | 11.2%, 5.7 s | 4.2%, 5.3 s | 0.1%, 5.0 s |
| Toad-eye Tart | 18.8%, 9.5 s | 9.2%, 8.4 s | 0.1%, 6.9 s |
| Dream Cake | 49.2%, 20.1 s | 29.5%, 17.2 s | 0.8%, 12.8 s |

The Dream Cake is well over the 6 to 10 s a bake should take for all but a good player: shorten its ring or slow its
heat first if it feels long by hand.

## Limits and notes

- The forced first Moonlight offer (`data/dungeon/moonlight_first_offer.tres`: Dream Shield, Moonstruck Glance, Alarm
  Clock, no Skip, outside the pity counters) is not modelled by the route sim or the economy sim. A new save's first
  run therefore draws a normal rarity-rolled first offer and moves the pity counters, where the game forces the fixed
  three and leaves the counters alone. This slightly skews the day-1 clear share and the "first rare in room 3-4"
  share for a brand-new save only; days 2-8 (the flag is set by then) are unaffected.

- Hexes are bought (they are an Obol sink), but their effect in combat is not modelled: a hexed card plays like
  its plain copy in the route sim.
- The cafe bot's positions (counter, machine, sink, chairs) are hardcoded from `shop_front.tscn`. Moving the
  furniture needs the constants in `EconomySim` updated.
- Pastry Time bakes are not tuned here (each recipe's numbers are the first hand-set ones). The bake bot is a model of
  two hands, not a measurement of players: its jinx rates rank the recipes, they do not promise a rate.
- Ingredients still spoil heavily (10-30 units a day). This keeps the Fridge meaningful, as the owner decided.
- Substance piles up for good players (about 70 kept by day 8). It never spoils, and a later Substance sink (or a
  Souffle price rise) has room.
