---
type: Architecture Decision Record
title: Dungeon balance targets a first boss win around day 6 with Obi's stars per day
description: 'RouteSim takes a per-day star loadout (an Obols estimate), feeds wells and skips optionals below half health; stars carry the progression; target: day 1 clears about half the combat nodes, the boss falls in about a third of day-6 runs and half of day-7 runs'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T11:16:11Z
status: stable
lifecycle: accepted
deciders: []
---

# Dungeon balance targets a first boss win around day 6 with Obi's stars per day

## Status

Accepted

## Context

ADR `enemy-numbers-are-tuned-with-a-greedy-route-sim-on-the-real-map-to-half-the-combat-nodes-cleared` tuned enemies for one first run with Obi's Heart only. The prototype now needs a length: a typical player should beat the Brood Queen around day 6. Every run starts from the starter deck, so what carries from day to day is Obi's stars, bought with the Obols of the cafe. Measured on the old numbers, no star loadout up to day 8 ever beat the boss, and the stars moved the share of combat nodes cleared only from about 34% to 52%.

## Decision

`RouteSim` (`tests/support/route_sim.gd`) takes a star loadout: `day=N` uses `DayProgress` (`data/balance/day_progress.tres`: stars owned at the start of day N's run: 0, 1, 2, 4, 6, 8, 9, 10, from an estimate of a good player's Obols at star prices 10 + 5 per star) over its `star_buy_order` (the Heart, then the defense and attack branches alternately, the healing star early); `stars=id:rank,...` sets one by hand, `none` locks sacrifice. The sim also feeds a node's sacrificial well before its guard when the heal is not wasted, and skips a planned optional fight below `optional_min_health` (half) of max health, as a careful player does. A node with a `RoomRecipe` (the stitched rooms, ADR `room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe`) is planned for the run seed by `RoomPlanner`, as the game builds it, so the sim fights the ramp's encounters of the room the player would get.

Ingredients follow the night, not the room count: a full run gathers about 30 (8 night slots take 15 to 20). Every gathering spot gives its two ingredients once (`presses = 1`), a stitched room keeps its always-kept spots (the entry's two, the feature's) plus `RoomStage.gather_spots` more from `data/dungeon/generation_settings.tres`: exactly one in a combat room, none or one in a perk room, and the yields follow the recipes (most take 2 flour): an entry barrel gives flour and sugar and the entry bush flour and a special (so every entry bakes a plain bun, SDD 15), the feature spot flour and a special, the other spots mostly butter (or flour) and one of bat wings, frog eyes, mushroom, spirit essence (`tools/rooms/build_sections.py`). The final room, the only hand-made room past the edge, keeps three one-press spots.

Target, greedy bot, rarest pick, `optional=0.5`, 100 runs a day: day 1 (no star) clears about half the combat nodes; the boss falls in at most about 5% of runs up to day 5, about a third on day 6 and about half on day 7. The stars carry the progression (stronger per-rank effects); enemies keep their archetypes and lose the numbers that drained every run before level 5.

Measured at this decision on the hand-made rooms: day 1 51% of combat nodes, boss win rate 0 / 0 / 0 / 1 / 6 / 36 / 56 / 56% on days 1-8 (about 40% of players have won by day 6, 74% by day 7). Re-measured on the stitched rooms with the central generation settings (60 runs a day): day 1 53% of combat nodes, boss win rate 0 / 0 / 0 / 3 / 10 / 48 / 60 / 57%; a run of n1..n5 gathers 28 to 36 ingredients (about 14 flour, 5 sugar, 4 bat wings, 4 frog eyes, 3 mushrooms, 3 butter, 1 spirit essence) plus 4 in the final room.

> Amended 2026-12-24 by ADR `gathering-spots-take-three-presses-each-giving-a-third`: a spot now holds one ingredient kind
> in a multiple of 3 units and takes exactly three presses of a third each.
>
> Amended 2026-12-30 by ADR `one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total`: a spot can be used 1 to 3 times and gives one unit per press;
> the room's table sets how many ingredients its spots give together, and depth changes only the rarity.

> Amended 2026-12-25 by ADR `the-bakery-economy-is-tuned-by-a-day-by-day-simulation-of-three-player-profiles`: `data/balance/day_progress.tres` is now the economy sim's
> measured good player (stars, Obols left, popularity, upgrades at the start of each day), no longer an estimate.

> Amended 2026-12-25 (final balance pass, `docs/balance/combat.md`): measured after the enemy retune, 100 runs a day,
> boss win rate 0 / 0 / 0 / 1 / 9 / 32 / 39 / 41% on days 1-8, day 1 49.9% of combat nodes. Accepted as is, with two
> misses against the target: day 7 is 39% (target about half) and day 5 is 9% (target about 5% at most). Day 7 differs
> from day 6 only by one star rank (+10 max HP), so an enemy change that lifts day 7 lifts days 5 and 6 as much, and the
> measured economy buys the same 9 stars on day 7. Closing it needs a stronger day-7 star or a design change, left to
> playtests.

> Amended 2026-12-27 by ADR `obi-s-moonstruck-star-raises-the-moonlight-cap-per-fight-through-witchpassives`: the star
> `might_desperation` in the day loadouts gives max Moonlight, no longer low-health damage. The numbers above were
> measured before that and are out of date; not re-measured.

## Consequences

- A new section's spots follow the same yield rule (`build_sections.py`); a retuned `gather_spots` row or presses changes the night's supply, so re-count it.
- The Obols schedule is an assumption, not a rule: when the cafe economy changes, re-estimate `data/balance/day_progress.tres` and re-measure. The debug menu's "Jump to day" (`DayJump`) builds the morning of day N from the same file (stars, Obols left over, popularity, upgrades), so a playtest starts where the numbers were measured.
- `day=` and `stars=` make the yardstick reproducible for any later tuning; the default (no argument) is still Obi's Heart only.
- The human player is not the greedy bot: the numbers place the curve, playtests confirm it.
- Supersedes the target of `enemy-numbers-are-tuned-with-a-greedy-route-sim-on-the-real-map-to-half-the-combat-nodes-cleared`; its method (RouteSim on the real map) stays.
