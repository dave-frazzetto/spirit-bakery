---
type: Architecture Decision Record
title: Ingredients have a rarity and gathering spots roll them by room depth
description: Ingredients get a rarity (common/uncommon/rare/exotic); every gathering spot's yield is rolled at room build from a depth table in IngredientDropSettings, seeded by room and spot path; Substance drops per won non-spawned enemy by fight role; the first room's guard pays its recipe's Substance
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T15:43:15Z
status: stable
lifecycle: accepted
deciders: []
---

# Ingredients have a rarity and gathering spots roll them by room depth

## Status

Accepted

## Context

Trello card "Balance amounts and prices of pastries" (sections 4 and 5, agreed 2026-12-24): finding ingredients felt
unrewarding and going deeper was not rewarded by the bakery. Every gathering spot carried hand-written `yields` in its
section scene (fixed per spot, blind to depth), Substance came only from the boss (and a silent default of 1 per
encounter), and only the Substance Souffle used it. The card asks for ingredient rarities, yields rolled by the room's
depth from a settings table (tunable like card rarity, but a separate system), Substance from fights only and in every
recipe, and a first room that always allows one Plain Bun.

## Decision

- `IngredientData.rarity` {COMMON, UNCOMMON, RARE, EXOTIC} replaces the unused `category`; `gather_weight` weighs an
  ingredient among those of its rarity (Ghostwheat 1.5: the most common). Ids stay (`flour`, `frog_eyes`,
  `frog_eye_tart`...): only display names change (Ghostwheat, Cobweb Sugar, Larva Milk, Deep Cave Bat Wings, Toad Eyes,
  Cursed Wisps, Toad-eye Tart), so saves and scenes keep working.
- `IngredientDropSettings` (`data/dungeon/ingredient_drop_settings.tres`, referenced by
  `DungeonSettings.ingredient_drops`) holds the gatherable pool (never Substance), rarity weights per map-level band
  (`IngredientDepthRow`), rolls per spot and units per roll by rarity, and the Substance per enemy by fight role
  (optional, guard, miniboss, boss).
- The yield is rolled per spot when the room is built (`IngredientDrops.roll_spot`, node-free): a rarity by the
  room's `MapNodeData.level`, then an ingredient of it, then its amount, `rolls_per_spot` times. The seed is the host's
  hash of the run seed, the node id and the room seed, combined with the spot's path in the layout: the same room gives
  the same on Continue and nothing new is saved. Section scenes carry no yields any more (`GatheringSpot.roll_by_depth`,
  on by default; `tools/rooms/build_sections.py` writes none).
- Substance: every enemy of a won encounter (spawned enemies are not in it, as for bones) drops by its fight's role
  (`IngredientDrops.substance_for`, `DungeonRun.substance_for`). `EncounterData.substance_reward` is removed.
- The first room keeps its recipe supply (ADR `edge-room-gathering-spots-are-generated-from-the-live-recipe-book`), minus
  the Substance: `RecipeSupply.split` skips `DungeonSettings.substance` and the room's guard drops at least the
  Substance that recipe needs (`RoomWorld.get_supply_substance`). With the Plain Bun at Ghostwheat + Substance, the
  first room bakes one once its guard is beaten (the owner's rule: the guard drops the Substance). A lost or
  abandoned first fight brings home Ghostwheat but no Substance, so nothing can be baked that day (not a soft-lock:
  sleeping still works); Obi's first-defeat beat still points at the cauldron, to revisit if that reads badly.
- Every recipe needs Substance; recipes are simpler (Bat-wing Biscuits: Bat Wings, Cobweb Sugar; Toad-eye Tart: Toad
  Eyes, Larva Milk; Substance Souffle: Ghostwheat, Cobweb Sugar, a lot of Substance; Dream Cake: Cursed Wisps, Glowing
  Mushroom, Ghostwheat, more Substance). Amounts, prices, drop weights and the Substance table are placeholders until
  the economy simulation of the final balancing PR.

> Amended 2026-12-24 by ADR `gathering-spots-take-three-presses-each-giving-a-third`: a spot now holds one ingredient kind
> in a multiple of 3 units and takes exactly three presses of a third each.
>
> Amended 2026-12-30 by ADR `one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total`: a spot can be used 1 to 3 times and gives one unit per press;
> the room's table sets how many ingredients its spots give together, and depth changes only the rarity.

> Amended 2026-12-25 by ADR `the-bakery-economy-is-tuned-by-a-day-by-day-simulation-of-three-player-profiles`: the economy sim set the Substance table (optional 1,
> guard 2, miniboss 4, boss 6 per enemy), the amount weights by depth (level 2 only 3s, level 3 3:1 for 3 / 6, level 4
> 2 / 1.5 / 0.5) and the recipe amounts and prices; the rarity weights are unchanged.

> Amended 2026-12-25 by ADR `a-recipe-appears-once-the-pantry-covers-one-pastry-and-recipes-take-one-ingredient-besides-substance`: exotic is now called
> legendary and every recipe but the Dream Cake takes one ingredient besides Substance.

> Amended 2026-12-30 by ADR `internal-names-match-player-facing-names-and-renamed-saved-ids-are-mapped-on-load`: the ids follow the
> display names now (`ghostwheat`, `toad_eyes`, `toad_eye_tart`...); old saves are mapped on load.

> Amended 2027-01-02 by ADR `every-monster-drops-its-own-ingredient-and-substance-is-no-longer-an-item`: fights pay the
> monsters' own drops instead of Substance. Spots still roll by depth, now from all 20 ingredients.

## Consequences

- Deeper rooms give rarer ingredients from one table a designer tunes in the Inspector; no section scene needs editing.
- Stitched entry sections no longer promise a Plain Bun; only the first room does, and only on a won guard fight.
- Fights won now cap the pastries a day (every recipe needs Substance), so Substance per fight and prices are the main
  levers of the coming economy simulation.
- The slot / batch planning, Pastry Time and the cafe are unchanged by this decision (the plan rework is a later slice).
