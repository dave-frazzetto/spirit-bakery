# Economy balance (Trello "Balance amounts and prices of pastries", section 8)

> 2027-01-02: measured before monsters dropped their own ingredients and Substance stopped being an item; not re-run.
> Monster, encounter and recipe names and prices below are the old ones.

Part 2 of the final balance pass (see `README.md`). The bakery economy (recipes, prices, Substance, gathering,
cafe guests, popularity, star and upgrade prices) is tuned with a sim that plays whole campaigns of days 1-8. Cards
and enemies are not changed here. ADR: `the-bakery-economy-is-tuned-by-a-day-by-day-simulation-of-three-player-profiles`.

> The economy was first tuned on 2026-12-24 with the timing bar ("What changed" below). Since then the recipes became
> simpler (one ingredient plus Substance, ADR
> `a-recipe-appears-once-the-pantry-covers-one-pastry-and-recipes-take-one-ingredient-besides-substance`) and Pastry
> Time became the two gauge bake with no bonus pastries (SDD 14). "Results" was re-run on 2026-12-25 on the game with
> both; no price, amount or other tuned value changed then.

> Since 2026-12-30 only one guest per chair sits and the familiar sells to the others at the counter (ADR
> `guests-without-a-chair-buy-at-the-counter-from-the-familiar`). The sim plays it, but nothing was retuned and
> "Results" was not re-run: it still shows the cafe where a freed chair was taken again.

> Since 2027-01-02 never more guests come than there are pastries on sale, and the bot bakes one pastry for every guest popularity
> can bring, also with drinks on the menu. Nothing was retuned and "Results" was not re-run: days with a small bake now
> bring fewer guests, and a drinks-only shift is no longer possible.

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
   rolls one kind by the room's depth and gives one unit per use (when these numbers were measured: 3, 6 or 9 units). The room she died in gives half of its spots. The
   abyss edge's recipe supply always comes. Each won enemy gives Substance by its role (`IngredientDrops.substance_for`).
   Recipes unlock as in the game: once the pantry covers one pastry.
4. **Bake plan.** An exhaustive search over the known recipes and the plan's slots (3, plus 1 with the Second Oven).
   It maximises the worth of one pastry for each guest popularity can bring (`guests_for(popularity)`, + 2 spares), priciest
   first.
   Every plan is checked against the real `BakePlanner`. Then the leftovers spoil, and Substance is kept.
5. **Pastry Time.** `BakeBot` (`tests/support/bake_bot.gd`) plays the real `CauldronBake` of each slot's recipe with
   the profile's hands: it sees the gauges late (reaction), presses early or late (jitter), stirs a little off speed
   and aims at a point of each zone that wanders. The slot comes out baked or jinxed, through `YieldCalculator`. Jinxed
   pastries form their own stack, as in the game.
6. **Cafe shift.** A bot plays the real `CafeSession` for 120 s:
   - it uses both hands, pastries first, and serves the oldest bubble;
   - walking is measured on the shop's real distances (counter, machine, sink and chairs), at 5.5 m/s with a 1.35
     detour factor;
   - with the Espresso Machine it brews drinks, taking `brew_seconds` per drink;
   - the counter needs no bot: `CafeSession` serves its guests itself, and the bake plan counts one pastry for each;
   - a jinxed pastry is served only when nothing else fits. It is hated 70% of the time and loved 30% (double price).
   Popularity, Obols and the failed bubbles come from the session's own events.
7. **Sleep.** Unsold pastries go to the compost.

Profiles (`EconomySim.profiles()`):

| profile | turn played by the random bot | optional fights taken | at the cauldron: reaction, press jitter, stir speed error, aim point (0 zone start, 1 zone end), its spread (gauge units) | step overhead in the cafe | seconds per espresso |
|---|---|---|---|---|---|
| struggling | 60% | 25% | 0.4 s, 0.13 s, 25%, 0.55, 6 | 1.2 s | 24 |
| okay | 30% | 50% | 0.3 s, 0.1 s, 20%, 0.55, 5 | 0.7 s | 17 |
| good | 0% | 50% | 0.2 s, 0.05 s, 10%, 0.6, 2.5 | 0.35 s | 12 |

Every bake hand taps at most 4 times and circles at most 2.5 turns per second, the limits SDD 14 calls humanly possible.
The bot sees the two levels and the zones, never the hidden jinx meter. A bake still running after 120 simulated
seconds would be cut off, counted as baked and reported; it never happened (0 of 36,000 bakes, 0 in the campaigns).

A random-bot share of 0.6 drops the rooms cleared on day 1 from 3.1 to about 2.5 per run, which matches "dies
early". The good player is the route sim's greedy bot, so its stars and day-6 to day-8 results are the ones the combat
balance (`combat.md`) is measured on.

Tests (invariants only, no data values pinned):
- `tests/unit/test_economy_sim_rules.gd`: on fixtures, the best plan is legal and uses only owned ingredients, the
  bake bot bakes a lazy bake, jinxes a twitchy one more as its hands get worse, keeps to its speed limits and repeats
  itself for a seed, and the cafe bot's shift ends.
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
$GODOT --headless --path . -s tests/support/run_economy_sim.gd -- 16 0 runs_in=... force=espresso_machine
# the bake bot alone: jinx rate, seconds and hand speed per recipe and profile (about 3 min)
$GODOT --headless --path . -s tests/support/run_economy_sim.gd -- bakes 2000
# combat check of a day's stars (from combat.md)
$GODOT --headless --path . -s tests/support/run_route_sim.gd -- 50 0 pick=rarest optional=0.5 day=3
```

In replay mode the stars are those of the saved runs. The fights are not replayed, so a change that buys stars at
other times is fully measured only by a fresh run.

## What changed (first tuning, 2026-12-24)

The recipe rows show that day's amounts. The prices still stand; the live amounts are in `data/recipes/`.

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

## Results (2026-12-25, 16 campaigns per profile, seeds 1-16, 8 days)

Fresh campaigns, dungeon runs included, on the current data with the bake bot. "stars" is the number of stars on that
day's run, after the morning's purchases. "bought / spent" counts the things bought that morning and the Obols spent.
"Obols at night" is the balance after the cafe.

### struggling

| day | income mean (p25 / med / p75) | rooms cleared | Substance | units gathered | spoiled | baked | slots jinxed | sold (drinks) | popularity | bought / spent | stars | hexes | Obols at night | upgrades owned | boss won |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 26.7 (19 / 22 / 26) | 2.5/7 | 8.4 | 25.5 | 11.4 | 4.7 | 10% | 4.4 (0.0) | 23 | 0.00 / 0.0 | 0.0 | 0.0 | 27 | - | 0% |
| 2 | 22.1 (18 / 22 / 30) | 2.2/7 | 7.5 | 22.7 | 9.1 | 4.5 | 6% | 4.2 (0.0) | 35 | 0.81 / 17.0 | 0.8 | 0.0 | 32 | - | 0% |
| 3 | 23.6 (18 / 22 / 30) | 2.4/7 | 7.0 | 25.7 | 10.7 | 5.0 | 9% | 4.9 (0.0) | 50 | 0.88 / 20.2 | 1.7 | 0.0 | 35 | - | 0% |
| 4 | 25.5 (17 / 24 / 26) | 2.4/7 | 7.9 | 24.0 | 8.9 | 5.0 | 8% | 4.8 (0.0) | 64 | 0.69 / 17.2 | 2.4 | 0.0 | 43 | - | 0% |
| 5 | 29.1 (18 / 28 / 35) | 2.6/7 | 8.2 | 27.4 | 10.9 | 5.5 | 4% | 5.4 (0.0) | 79 | 1.00 / 29.5 | 3.4 | 0.0 | 43 | - | 0% |
| 6 | 35.9 (21 / 37 / 49) | 2.9/7 | 10.2 | 34.7 | 12.2 | 7.5 | 2% | 7.5 (0.0) | 94 | 0.75 / 25.0 | 4.1 | 0.0 | 54 | - | 0% |
| 7 | 25.2 (17 / 19 / 29) | 2.4/7 | 8.4 | 24.9 | 8.6 | 5.4 | 5% | 5.3 (0.0) | 99 | 1.00 / 34.8 | 5.0 | 0.1 | 44 | - | 0% |
| 8 | 29.4 (20 / 28 / 33) | 2.7/7 | 9.3 | 27.6 | 12.2 | 5.1 | 10% | 4.4 (0.0) | 100 | 0.69 / 22.8 | 5.5 | 0.3 | 51 | - | 0% |

### okay

| day | income mean (p25 / med / p75) | rooms cleared | Substance | units gathered | spoiled | baked | slots jinxed | sold (drinks) | popularity | bought / spent | stars | hexes | Obols at night | upgrades owned | boss won |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 32.2 (27 / 31 / 34) | 2.9/7 | 12.7 | 30.4 | 12.6 | 5.9 | 2% | 5.4 (0.0) | 26 | 0.00 / 0.0 | 0.0 | 0.0 | 32 | - | 0% |
| 2 | 32.4 (22 / 31 / 35) | 2.7/7 | 11.3 | 29.8 | 12.2 | 5.9 | 2% | 5.7 (0.0) | 43 | 1.06 / 21.8 | 1.1 | 0.0 | 43 | - | 0% |
| 3 | 43.9 (29 / 46 / 49) | 3.2/7 | 13.3 | 40.7 | 16.8 | 7.9 | 5% | 7.6 (0.0) | 66 | 1.25 / 31.2 | 2.3 | 0.0 | 56 | - | 0% |
| 4 | 52.0 (43 / 54 / 62) | 3.6/7 | 15.7 | 42.4 | 15.4 | 8.9 | 6% | 8.5 (0.0) | 88 | 1.25 / 38.5 | 3.6 | 0.0 | 69 | - | 0% |
| 5 | 62.7 (46 / 59 / 68) | 3.8/7 | 19.0 | 48.4 | 17.9 | 10.1 | 2% | 9.8 (0.0) | 99 | 1.56 / 51.2 | 4.9 | 0.2 | 80 | - | 0% |
| 6 | 66.6 (56 / 62 / 84) | 3.9/7 | 23.4 | 51.0 | 13.4 | 12.4 | 6% | 12.1 (0.0) | 100 | 1.69 / 58.5 | 6.1 | 0.7 | 89 | - | 0% |
| 7 | 51.2 (41 / 50 / 61) | 3.5/7 | 17.6 | 41.6 | 12.2 | 9.8 | 5% | 9.8 (0.4) | 100 | 1.44 / 61.8 | 7.2 | 0.9 | 78 | espresso_machine 12% | 0% |
| 8 | 64.5 (40 / 68 / 82) | 3.7/7 | 20.8 | 45.2 | 16.9 | 9.3 | 4% | 9.3 (1.7) | 100 | 0.81 / 45.2 | 7.7 | 1.0 | 97 | espresso_machine 38% | 0% |

### good

| day | income mean (p25 / med / p75) | rooms cleared | Substance | units gathered | spoiled | baked | slots jinxed | sold (drinks) | popularity | bought / spent | stars | hexes | Obols at night | upgrades owned | boss won |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 38.4 (27 / 40 / 49) | 3.2/7 | 15.1 | 36.6 | 18.2 | 6.0 | 0% | 5.4 (0.0) | 26 | 0.00 / 0.0 | 0.0 | 0.0 | 38 | - | 0% |
| 2 | 64.8 (55 / 63 / 73) | 4.1/7 | 21.7 | 58.3 | 30.9 | 8.9 | 0% | 7.9 (0.0) | 50 | 1.38 / 29.2 | 1.4 | 0.0 | 74 | - | 0% |
| 3 | 63.4 (51 / 72 / 79) | 4.1/7 | 22.7 | 56.4 | 25.6 | 10.2 | 0% | 9.6 (0.0) | 79 | 2.12 / 60.0 | 3.5 | 0.0 | 77 | - | 0% |
| 4 | 85.7 (63 / 81 / 100) | 4.6/7 | 27.8 | 62.2 | 25.2 | 12.2 | 0% | 12.1 (0.0) | 97 | 1.88 / 61.0 | 5.1 | 0.3 | 102 | - | 0% |
| 5 | 104.7 (56 / 100 / 150) | 4.8/7 | 32.8 | 67.5 | 28.5 | 12.5 | 0% | 12.2 (0.0) | 100 | 2.00 / 73.2 | 6.6 | 0.8 | 134 | - | 12% |
| 6 | 117.1 (87 / 115 / 137) | 5.5/7 | 43.6 | 82.1 | 37.2 | 14.5 | 0% | 14.7 (2.2) | 100 | 2.00 / 104.5 | 8.1 | 0.9 | 146 | espresso_machine 38% | 19% |
| 7 | 99.5 (77 / 100 / 110) | 5.1/7 | 40.6 | 74.4 | 35.1 | 12.8 | 0% | 13.6 (4.9) | 100 | 2.31 / 121.9 | 9.4 | 1.5 | 124 | espresso_machine 81% | 12% |
| 8 | 121.1 (112 / 123 / 140) | 6.0/7 | 50.8 | 91.1 | 46.1 | 14.5 | 0% | 15.2 (5.6) | 100 | 1.19 / 62.8 | 10.1 | 1.8 | 182 | espresso_machine 94% | 19% |

### Targets

- **Day 1: an okay first run and bake earns at least about 20 Obols** (the first star and the first hex cost 20). Met:
  - median 22 for a struggling player, 31 for an okay one, 40 for a good one (means 27 / 32 / 38);
  - it is a floor, and it was already exceeded with the timing bar (okay: mean 35, median 34 on the same runs). The
    heat and stir bake lowered it slightly, so prices are left alone.
- **Afterwards: about one thing per good day.** Met: 0.7-1.0 purchases a morning for a struggling player, 0.8-1.7 for an
  okay one, 1.2-2.3 for a good one. The n-th star costs 20 + 4(n-1).
- **The good player's stars follow the combat schedule** (`day_progress.tres`: 0 / 1 / 3 / 4 / 6 / 8 / 9 / 10). Met: means
  0 / 1.4 / 3.5 / 5.1 / 6.6 / 8.1 / 9.4 / 10.1, closer than with the timing bar (0 / 1.5 / 3.7 / 5.4 / 7.1 / 8.6 / 10.0 /
  10.8). The file is kept.
- **Deeper runs earn more.** Met: over all profiles and days, 2 rooms cleared earn 22 on average, 3 earn 37, 4 earn 60,
  5 earn 98 and 6 earn 120. By day 8 the Dream Cake is known in 25% / 50% / 100% of campaigns.

### Before vs after: timing bar and heat and stir

"Before" is the game on `main` (timing bar, Good / Perfect bonuses, the same recipes and prices) replayed on the saved
dungeon runs of the campaigns above: the same rooms and fights, only the bakery differs. A replay cannot re-fight with
the stars it would have bought, so its boss wins are not compared.

| profile | | day 1 | day 2 | day 3 | day 4 | day 5 | day 6 | day 7 | day 8 |
|---|---|---|---|---|---|---|---|---|---|
| struggling | before income mean | 32.1 | 29.4 | 30.1 | 36.1 | 45.4 | 49.9 | 40.7 | 43.2 |
| struggling | after income mean | 26.7 | 22.1 | 23.6 | 25.5 | 29.1 | 35.9 | 25.2 | 29.4 |
| struggling | before income median | 28 | 30 | 27 | 37 | 47 | 54 | 35 | 47 |
| struggling | after income median | 22 | 22 | 22 | 24 | 28 | 37 | 19 | 28 |
| struggling | before baked | 7.2 | 6.6 | 7.1 | 7.4 | 8.8 | 10.8 | 8.4 | 7.1 |
| struggling | after baked | 4.7 | 4.5 | 5.0 | 5.0 | 5.5 | 7.5 | 5.4 | 5.1 |
| struggling | before stars | 0.0 | 1.1 | 2.2 | 3.1 | 4.2 | 5.3 | 6.2 | 6.9 |
| struggling | after stars | 0.0 | 0.8 | 1.7 | 2.4 | 3.4 | 4.1 | 5.0 | 5.5 |
| okay | before income mean | 34.8 | 44.6 | 54.5 | 73.7 | 76.8 | 77.4 | 66.2 | 76.8 |
| okay | after income mean | 32.2 | 32.4 | 43.9 | 52.0 | 62.7 | 66.6 | 51.2 | 64.5 |
| okay | before income median | 34 | 45 | 53 | 77 | 80 | 86 | 62 | 73 |
| okay | after income median | 31 | 31 | 46 | 54 | 59 | 62 | 50 | 68 |
| okay | before baked | 8.9 | 9.6 | 11.7 | 12.7 | 14.4 | 17.6 | 14.2 | 12.6 |
| okay | after baked | 5.9 | 5.9 | 7.9 | 8.9 | 10.1 | 12.4 | 9.8 | 9.3 |
| okay | before stars | 0.0 | 1.1 | 2.8 | 4.2 | 5.9 | 7.2 | 8.1 | 8.8 |
| okay | after stars | 0.0 | 1.1 | 2.3 | 3.6 | 4.9 | 6.1 | 7.2 | 7.7 |
| good | before income mean | 44.1 | 68.6 | 70.9 | 100.5 | 116.0 | 126.6 | 108.8 | 125.4 |
| good | after income mean | 38.4 | 64.8 | 63.4 | 85.7 | 104.7 | 117.1 | 99.5 | 121.1 |
| good | before income median | 40 | 61 | 66 | 101 | 130 | 123 | 104 | 129 |
| good | after income median | 40 | 63 | 72 | 81 | 100 | 115 | 100 | 123 |
| good | before baked | 9.2 | 13.3 | 15.9 | 17.7 | 18.1 | 19.9 | 18.1 | 20.5 |
| good | after baked | 6.0 | 8.9 | 10.2 | 12.2 | 12.5 | 14.5 | 12.8 | 14.5 |
| good | before stars | 0.0 | 1.5 | 3.7 | 5.4 | 7.1 | 8.6 | 10.0 | 10.8 |
| good | after stars | 0.0 | 1.4 | 3.5 | 5.1 | 6.6 | 8.1 | 9.4 | 10.1 |

Over the 8 days a struggling player earns 29% less, an okay one 20% less and a good one 9% less. The bonus pastries
are gone; a good player loses least because the guests, not the pastries, already limited most of those days, and
almost nothing is jinxed. These incomes are back near the ones the economy was accepted with on 2026-12-24 (day 8
means 32 / 57 / 116; stars 5.9 / 7.9 / 9.7). The game in between, with the simpler recipes and still the bonuses, paid
more than that.

### The bakes

The owner played the first hand-set numbers (desktop and phone) and found the pricier bakes too hard: every bake should
last not much more than the Plain Bun's, which was great. Every recipe but the bun was made about as wide and lazy as
the bun (2026-12-25); prices and amounts are unchanged. 2000 bakes per cell (`bakes 2000`): share jinxed, then the mean
seconds of a clean bake.

| recipe | struggling before | after | okay before | after | good before | after |
|---|---|---|---|---|---|---|
| Plain Bun (unchanged) | 0%, 5.3 s | 0%, 5.3 s | 0%, 5.1 s | 0%, 5.1 s | 0%, 4.9 s | 0%, 4.9 s |
| Bat-wing Biscuits | 0.8%, 6.2 s | 0.1%, 5.0 s | 0.1%, 6.0 s | 0%, 4.9 s | 0%, 5.9 s | 0%, 4.7 s |
| Larva Milk Custard | 6.8%, 9.7 s | 0.1%, 5.4 s | 2.3%, 9.1 s | 0%, 5.2 s | 0%, 8.3 s | 0%, 5.0 s |
| Substance Souffle | 14.0%, 7.5 s | 0.2%, 5.0 s | 6.2%, 7.2 s | 0%, 4.9 s | 0%, 6.9 s | 0%, 4.7 s |
| Toad-eye Tart | 17.6%, 11.0 s | 0.2%, 5.5 s | 7.1%, 9.9 s | 0%, 5.3 s | 0.1%, 8.2 s | 0%, 5.1 s |
| Dream Cake | 48.9%, 39.2 s | 0.2%, 5.7 s | 25.1%, 31.4 s | 0.1%, 5.5 s | 0.3%, 22.2 s | 0%, 5.3 s |

| recipe | heat zone | per press / sinks per s | stir zone | per turn / sinks per s | ring |
|---|---|---|---|---|---|
| Plain Bun | 40 to 80 | 12 / 12 | 40 to 80 | 14 / 10 | 3 s |
| Bat-wing Biscuits | 48 to 88 | 12 / 14 | 36 to 76 | 14 / 9 | 3 s |
| Larva Milk Custard | 30 to 68 | 12 / 10 | 42 to 82 | 14 / 10 | 3 s |
| Substance Souffle | 46 to 86 | 12 / 13 | 30 to 68 | 14 / 9 | 3.2 s |
| Toad-eye Tart | 44 to 84 | 12 / 13 | 40 to 80 | 14 / 10 | 3.2 s |
| Dream Cake | 46 to 84 | 12 / 12 | 38 to 76 | 14 / 10 | 3.5 s |

A thumb on a phone is slower than these hands. With at most 1.5 turns a second, 40% stir error and 0.5 s reaction
(`bakes 1000 set=max_turns_per_sec:1.5,stir_error:0.4,reaction:0.5`) every recipe takes 7 to 9 s (the Plain Bun 8.8 s)
and at most 0.1% jinx.

The campaign tables above were run with the earlier, harder bakes. The same campaigns (seeds 1-16, fresh runs) with the
easier bakes, no price or amount changed, mean income per day 1-8:

| profile | harder bakes | easier bakes |
|---|---|---|
| struggling | 27 22 24 26 29 36 25 29 | 27 25 23 27 30 36 27 35 |
| okay | 32 32 44 52 63 67 51 65 | 34 34 45 57 64 72 52 76 |
| good | 38 65 63 86 105 117 100 121 | 37 64 62 85 104 115 100 123 |

A struggling and an okay player earn a little more (fewer jinxed pastries), a good one the same, and the first day still
clears 20 Obols (medians 22 / 31 / 35). A clean shift is now 11 to 15 s of baking.

### Upgrade A/B (bakery replay, upgrade owned from day 1, mean income per day 1-8)

| profile | none | Espresso Machine | Second Oven | Fridge |
|---|---|---|---|---|
| struggling | 27 22 24 26 29 36 25 29 | 28 34 35 36 42 46 39 44 | 27 22 22 26 29 36 26 33 | 27 27 26 25 32 41 28 34 |
| okay | 32 32 44 52 63 67 51 64 | 43 54 61 71 70 67 57 69 | 32 34 45 56 67 72 52 61 | 32 35 51 64 75 81 64 68 |
| good | 38 65 63 86 105 117 100 121 | 53 89 88 98 120 120 103 123 | 39 64 65 91 113 121 105 122 | 38 66 78 102 134 136 120 137 |

- **Espresso Machine (80)**: +2 to +25 a day, most in the first days for an okay or good player and from day 2 on for a
  struggling one. It pays back within the 8 days.
- **Fridge (300)**: +0 to +30 a day, growing as the hauls grow.
- **Second Oven (250)**: **earns almost nothing** (-3 to +8 a day). The guests and the Substance limit a
  day, not the number of recipe slots. Design question for the owner: give the oven a reason (more guests, a bigger plan
  only for pastries kept with the Fridge, a fourth recipe with its own demand), or take it off sale.

## Combat check of the star schedule (2026-12-24, route sim, `pick=rarest optional=0.5`)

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

Inside the economy sim, which counts each campaign's real stars, the good player beats the boss in 19% / 12% / 19%
of runs on days 6 / 7 / 8 (16 runs each, noisy).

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
- The simulated player plans as if every bake came out: she does not avoid a recipe she often jinxes.
- The bake bot is a model of two hands, not a measurement of players: its jinx rates rank the recipes, they do not
  promise a rate. Whether the easier bakes feel right on a phone is for play to say.
- Ingredients still spoil heavily (9-46 units a day). This keeps the Fridge meaningful, as the owner decided.
- Substance piles up for good players (about 50 kept by day 8). It never spoils, and a later Substance sink (or a
  Souffle price rise) has room.
