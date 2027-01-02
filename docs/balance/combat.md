# Combat and rarity balance (final balance pass, part 1)

> 2027-01-02: measured before monsters dropped their own ingredients and Substance stopped being an item; not re-run.
> Monster, encounter and recipe names and prices below are the old ones.

Branch `slice-final-balance`, data of origin/main 44665d19 (after PR #214) as "before". The rules that changed since the
last tuning (ADR `dungeon-balance-targets-a-first-boss-win-around-day-6`): the 10-card starter deck, staggered identical
enemies, the Moonlight reserve meter (cap 10, locking, a break frees the locked room and keeps the free Moonlight), card
colours / Linker, the cauldron single-colour rule, the two rarity pity counters with a per-room ceiling, gathering in
three presses, Substance per enemy. **No card was changed.** Decision record: ADR
`rarity-pity-is-tuned-so-early-fights-feed-a-first-rare-in-room-3-or-4-and-enemies-are-retuned-for-the-reserve-meter`.

## 1. Bots and the Moonlight rules

Both bots play on real engine clones, so they follow the reserve meter rules by construction: GREEDY simulates every
ordered play list of the hand (with sacrifices) through the enemy turn, STRONG (`CombatPlanner`) searches play /
sacrifice sequences on `clone()`s, and its state key already holds the free Moonlight (a witch status), the locked
Moonlight (`L<n>`) and each sequence entry's gate state (lit / unlit / unevaluated). `clone()` copies
`moonlight_locked`. Nothing in either bot reasons about the old reset-on-break, so no bot logic changed; only a stale
comment ("the hand is 3") was fixed.

To make this checkable, `CombatSim.moonlight_stats` now reports per fight batch: spenders played lit / unlit, Moon-phase
links that fizzled, sequence breaks, breaks that freed locked Moonlight, and cards played per turn
(`run_combat_sim.gd` prints it under every fight). A spender-heavy deck against `moth_and_beetle`, 20 fights each:

```sh
$GODOT --headless --path . -s tests/support/run_combat_sim.gd -- fight <strong|greedy|random> 20 0 enc=moth_and_beetle \
  deck=starter+full_moon+masquerade+moonfall+comet_shower+dream_shield+waning_moon
```

| Bot | Win | Spenders lit | Breaks (freeing locked Moonlight) | Moon-phase fizzled |
| --- | --- | --- | --- | --- |
| RANDOM | 0% | 0 / 34 (0%) | 48 (0) | 2 |
| GREEDY | 90% | 22 / 103 (21%) | 121 (5) | 0 |
| STRONG | 95% | 41 / 108 (38%) | 136 (16) | 1 |

The lit rate rises with the bot's strength and the strong bot delays big spenders until the meter covers them; the
remaining unlit plays are mostly the 9- and 6-cost spenders, which the meter rarely reaches in a 3-mana turn (see the
Card Lab table below). Cards played per turn with the starter deck against `mite_pair` (used for the Card Lab):
STRONG 1+ 100%, 2+ 100%, 3+ 99%, 4+ 81%, 5+ 27%; GREEDY 100 / 97 / 90 / 61 / 14%.

## 2. Route sim, days 1-8

```sh
# one process per day (days 5-8 split in two by seed offset), then merge per day
$GODOT --headless --path . -s tests/support/run_route_sim.gd -- 100 0 pick=rarest optional=0.5 day=<1..4>
$GODOT --headless --path . -s tests/support/run_route_sim.gd -- 50 <0|50> pick=rarest optional=0.5 day=<5..8>
$GODOT --headless --path . -s tests/support/run_route_sim.gd -- merge day<N>_*.txt
```

100 runs a day, seeds 1-100, greedy bot, rarest pick, half the optional fights. Every route now has 7 combat nodes, so the
share of combat nodes cleared moves in steps of 14.3%.

| Day (stars) | Before: mean share | Before: cleared >= half | Before: boss win | After: mean share | After: cleared >= half | After: boss win | Target |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 (0) | 46.7% | 45% | 0% | **49.9%** | 55% | 0% | about half the combat nodes |
| 2 (1) | 49.9% | 60% | 0% | 50.9% | 62% | 0% | |
| 3 (2) | 52.3% | 68% | 0% | 53.4% | 72% | 0% | |
| 4 (4) | 53.0% | 74% | 0% | 55.9% | 70% | 1% | about 5% at most |
| 5 (6) | 58.7% | 73% | 3% | 62.3% | 76% | 9% | about 5% at most |
| 6 (8) | 66.1% | 78% | 9% | 75.4% | 86% | **32%** | about a third |
| 7 (9) | 70.4% | 81% | 21% | 80.6% | 89% | **39%** | about half |
| 8 (10) | 72.1% | 82% | 25% | 81.1% | 89% | 41% | |

Day 1 and day 6 are on target. Day 7 (39%) stays below "about half" and day 5 (9%) a little above "about 5%": day 7 differs
from day 6 only by the third rank of Warm Wick (+10 max HP, `data/balance/day_progress.tres`), so any enemy change that
lifts day 7 by ten points lifts days 5 and 6 about as much. The economy pass then measured the same 9 stars on day 7
(`economy.md`, "Combat check"), so neither pass closes the gap: the two misses (day 7 at 39% against about half, day 5
at 9% against about 5%) are accepted and recorded in an amendment to ADR
`dungeon-balance-targets-a-first-boss-win-around-day-6`. Closing them needs a stronger day-7 star (or a design change),
left to playtests.

Every `abyss_devourer` number below (deaths, win rates, the 64 HP change) was measured while it had two Ember Mites
beside it and a Brood action in its first loop. Both are removed (it now fights alone) and nothing was re-measured.

What killed runs before (deaths per encounter, day 6): `abyss_devourer` 29, `husk_wisp_beetle` 25, `sac_and_beetle` 11,
`miniboss_shell_wall` 10, `miniboss_hex_circle` 6, `miniboss_stone_court` 4. Two of the five miniboss dens were walls
for a witch at 55-70 HP (Shell Wall 0-9% won, Hex Circle 0%); the route sim takes the den from 70% health, so they ended
about one run in six on days 6-8. The identical-enemy stagger made both harder: two Shell Beetles now pinch on
alternating turns and two Hex Moths keep Frail up every turn.

Per encounter, day 6 (win rate, witch HP at the start):

| Encounter | Before | After |
| --- | --- | --- |
| miniboss_shell_wall | 9% (52 HP) | 33% (55 HP) |
| miniboss_hex_circle | 0% (59 HP) | 100% (60 HP) |
| miniboss_stone_court | 33% | 44% |
| husk_wisp_beetle (L5 guard) | 64% (29 HP) | 79% (33 HP) |
| sac_and_beetle (L5 guard) | 78% (31 HP) | 83% (36 HP) |
| abyss_devourer (boss) | 24% of 38 reached (24 HP) | 60% of 53 reached (28 HP) |

### Changes (enemies, encounters, one star; cards untouched)

| File | Before | After | Why |
| --- | --- | --- | --- |
| `data/enemies/shell_beetle.tres` | 2 shield charges | 1 | Every wall (L5 guards, two dens) holds a Beetle; with two copies staggered and a Wisp the charges ate most of a starter-like deck's hits |
| `data/enemy_actions/beetle_pinch.tres` | Pinch 8 | 7 | Two staggered Beetles pinch every turn now |
| `data/enemy_actions/moth_shroud.tres` | Frail 2 | 1 | Two staggered Moths kept Frail 4 up every turn (Hex Circle) |
| `data/enemies/stone_husk.tres` | 40 HP | 36 | L5 guard `husk_wisp_beetle`, the top killer on every day |
| `data/enemies/abyss_devourer.tres` | 70 HP | 64 | Boss win once reached was about 60%; lifts days 6-7 |
| `data/encounters/miniboss_shell_wall.tres` | 2 Beetles, Wisp, Moth | 2 Beetles, Moth | The den keeps its identity (two staggered Beetles); a hard optional, about a third won at 55 HP, half at 65 HP |
| `data/encounters/miniboss_hex_circle.tres` | 2 Moths, Husk, Beetle | 2 Moths, Husk | Same: the circle of two Moths stays |
| `data/familiars/obi/stars/kindly_glow.tres` (Kindly Glow) | heal 1 per rank after a won fight | 2 | Stars carry the progression (ADR): moves days 4+ only, day 1 untouched |

Rejected on the way: a lower Lantern Wisp shield (every L3-L5 fight with a Wisp, day 1 would jump); dropping dens from the
ramp (removes content). The two trimmed dens stay within PRD `miniboss-rooms` ("up to four" existing enemies); a den now
pays 5 bones less (one enemy fewer).

### Combat sim, starter deck only (a stress check, no stars, no reward cards)

```sh
$GODOT --headless --path . -s tests/support/run_combat_sim.gd -- fight greedy 100 0 enc=<id> hp=<40|60>
$GODOT --headless --path . -s tests/support/run_combat_sim.gd -- fight strong 40 0 enc=<mite_pair|mite_swarm> hp=40
```

| Encounter (HP) | Before win (HP lost when won) | After |
| --- | --- | --- |
| mite_pair (40), GREEDY | 100% (1.6) | 100% (1.6) |
| mite_pair (40), STRONG | 100% (1.4) | 100% (1.4) |
| mite_swarm (40), GREEDY / STRONG | 100% (6.6) / 100% (6.9) | 100% (6.6) / 100% (6.9) |
| beetle_lone (40) | 100% (11.2) | 100% (8.1) |
| puffcap_swarm (40) | 100% (13.2) | 100% (13.2) |
| husk_wisp_beetle (40) | 2% | 13% |
| sac_and_beetle (40) | 30% | 65% |
| miniboss_shell_wall (60) | 0% | 0% |
| miniboss_hex_circle (60) | 0% | 92% |
| miniboss_stone_court (60) | 0% | 0% |
| miniboss_ember_host (60) | 5% | 11% |
| miniboss_brood_nest (60) | 7% | 8% |
| abyss_devourer (60) | 0% | 0% |

The bare 10-card starter deck cannot beat the dens or the boss (by design: the run's reward cards and stars do); the
multi-copy fights (`mite_swarm`, `puffcap_swarm`, two-copy dens) are where the stagger shows.

## 3. Rarity pity

Not modelled: the forced first Moonlight offer of a new save (`moonlight_first_offer.tres`, no Skip, outside the pity
counters). The sims roll that first offer normally, so the day-1 numbers below are slightly off for a brand-new save
only (see `economy.md`, "Limits and notes").

`data/dungeon/reward_pool.tres` (each slot: base + step per settled offer in a row without that rarity, clamped by the
room's ceiling; entry 1 of a table is map level 1, the abyss edge):

| Field | Before (placeholder) | After |
| --- | --- | --- |
| `uncommon_base` | 0.15 | 0.25 |
| `uncommon_pity_step` | 0.08 | 0.10 |
| `rare_base` | 0.03 | 0.08 |
| `rare_pity_step` | 0.04 | 0.12 |
| `uncommon_ceiling_by_level` | 0, 0.3, 0.4, 0.45, 0.5 | 0, 0.3, 0.45, 0.5, 0.55 |
| `rare_ceiling_by_level` | 0, 0, 0.15, 0.25, 0.3 | 0, 0, 0.55, 0.55, 0.6 |

Why: rooms 1-2 can never show a rare, so the rare counter is simply the number of level-up offers before room 3 (1 to 4).
A steep rare step with a high room-3 ceiling turns those offers into the room-3 chance: 2 early offers give 0.32 a slot
(69% for at least one rare in three), 4 give 0.55 (91%). The bases stay above zero because the bone shop rolls them with
no pity (5 cards: about 1.25 uncommons and a 34% chance of a rare per stock from room 3 on).

The route sim now prints these per run (`RouteSim.format_rarity`). Day 1 / day 4 / day 6, 100 runs each, after:

| Level | Offers per room entered (d1 / d4 / d6) | Uncommon share of slots (d4) | Rare share of slots (d4) | Offers with an uncommon+ (d4) | Offers with a rare (d4) |
| --- | --- | --- | --- | --- | --- |
| 1 | 1.00 / 1.00 / 1.00 | 0% | 0% | 0% | 0% |
| 2 | 1.16 / 1.16 / 1.16 | 27% | 0% | 63% | 0% |
| 3 | 1.06 / 1.12 / 1.25 | 36% | 26% | 92% | 56% |
| 4 | 0.52 / 0.83 / 0.98 | 31% | 21% | 84% | 44% |
| 5 | 0.09 / 0.39 / 0.56 | 22% | 25% | 78% | 56% |

| | Before, day 1 | Before, day 6 | After, day 1 | After, day 4 | After, day 6 |
| --- | --- | --- | --- | --- | --- |
| Offers per run | 3.50 | 4.73 | 3.73 | 4.33 | 5.17 |
| First uncommon+ at level 2 / 3 / never | 58 / 24 / 12% | 58 / 31 / 2% | 66 / 28 / 2% | 66 / 29 / 1% | 66 / 30 / 0% |
| First rare at level 3 / 4 / later / never | 23 / 5 / 1 / 71% | 32 / 13 / 19 / 36% | 59 / 16 / 1 / 24% | 61 / 20 / 4 / 15% | 64 / 22 / 10 / 5% |
| Offers until the first rare (3rd / 4th / 5th) | 16 / 13 / 0% | 19 / 21 / 21% | 45 / 29 / 1% | 45 / 35 / 4% | 46 / 35 / 13% |

Room 1 commons only, room 2 uncommons in about two offers of three, rares from room 3, the first rare in room 3 or 4 in
80-86% of runs (the "never" runs on day 1 are runs that die before room 3 gives an offer).

**Playing early fights against skipping them** (same 40 seeds, day 4, `optional=1` takes every optional fight, `optional=0`
none; the den follows its own 70% health rule):

```sh
$GODOT --headless --path . -s tests/support/run_route_sim.gd -- 40 0 pick=rarest optional=<0|1> day=4
```

| | Skip optional fights | Play every optional fight |
| --- | --- | --- |
| Fights won in rooms 1-2 | 2 | 5 |
| Offers per run | 3.15 | 5.30 |
| Offers in room 2 | 0.45 | 2.00 |
| First rare in room 3 / 4 / later / never | 20 / 48 / 5 / 28% | 82 / 18 / 0 / 0% |
| Rares per run | 1.02 | 2.15 |
| Cleared at least half the combat nodes | 75% | 95% |

Skipping costs two offers before room 3, delays the first rare by about a room and leaves 28% of runs with no rare at
all. Obi's level costs (`DungeonSettings`: 5 bones a level, growth 1.6) were left alone: rooms 1-2 give 2.2 offers on
average (1 with no optional fight, 3 with all), enough to feed the counters; rooms 4-5 give few offers because the
geometric costs outrun the bones, which is the ADR `obi-levels-trigger-card-offers` curve.

## 4. Card Lab meter prices (`tools/card_lab/score.js`)

The old pay chance was `chain^n` with n = the first card of a clean chain whose meter covers the cost (0, 1, 3, 6, 10):
it assumed every card before the spender linked, the reset-on-break rule of PR #198. Under the corrected rule a break
keeps the free Moonlight, so the meter grows by at least 1 a card whether the chain links or not. New derivation:
every turn of up to five cards, each card after the first linking at the `chain` slider's chance (a link adds its place
in the sequence, a break adds 1), capped at 10; the spender pays on the first card that sees enough, weighted by the
measured share of turns that reach that card, `REACH = [1, 1, 0.95, 0.7, 0.2]` (combat sim above). Locking is left out
of a single card's price (what other spenders lock first). The slider now reads "the next card links".

| Spend cost | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8-10 | 11+ |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Pay chance before (chain 0.7) | 70% | 49% | 49% | 34% | 34% | 34% | 24% | 24% | 0 |
| Pay chance after | 100% | 95% | 88% | 66% | 44% | 40% | 13% | 7% | 0 |

`MOON_PHASE_PRICE` (points per Moonlight a Moon-phase link takes from the spenders after it): the old 0.5 times the ratio of
the mean drop in pay chance per extra Moonlight over the game's 23 active spend costs, 0.133 after against 0.077 before:
**0.85**. SCORE changes (no card file touched): every active spender gains 0.3 to 5.5 points (Goodnight Kiss -0.1 -> 5.4,
Moonstruck Glance -0.2 -> 3.9, Pond Reflection -4.1 -> -1.0, Alarm Clock -1.1 -> 1.7, Comet Shower 1.9 -> 4.3 ...), the three
Moon-phase cards lose 0.3-0.7 (Counting Breaths 1.7 -> 1.3, Dream Bridge -1.1 -> -1.4, Waning Moon -1.0 -> -1.7), the
inactive Full Moon (spend 9) loses 1.7. Cheap spenders now read "strong" or "too strong" on the page: a card question
for the Card Lab, not for this pass. No spend or Moon-phase cost is above the cap of 10.

## 5. Tests

`test_combat_balance` asserted no win rates or turn counts (only that fights end, bots play fair and runs report), so it
needed no threshold change. `test_route_sim` checks the new rarity sums count each run and each offer once.
