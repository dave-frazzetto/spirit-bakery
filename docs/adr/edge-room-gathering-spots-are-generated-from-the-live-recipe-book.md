---
type: Architecture Decision Record
title: Edge room gathering spots are generated from the live recipe book
description: The first room's gathering spots are generated from the live recipe book so they always bake the cheapest recipe
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T22:30:29Z
status: stable
lifecycle: accepted
deciders: []
---

# Edge room gathering spots are generated from the live recipe book

## Status

Accepted

## Context

The edge of the abyss, the first dungeon room, had nothing to gather, so a witch who lost its one fight could go home with
nothing to bake. The owner wants several gathering spots there that always give enough for at least the cheapest recipe of
the spell book, and that promise must survive any later change to the recipes.

## Decision

- `RecipeSupply` (node-free, `features/dungeon/logic/`) picks the cheapest recipe of `DayCycle.book()`: the fewest
  ingredients in total among the recipes whose `slot_cost` fits the night (`NightConfig.total_slots`); a tie goes to the
  lower `walk_in_price`, then the book's order. It splits one batch over the spots, two ingredients each, at least two spots.
- `RecipeSupplySpots` (`features/dungeon/world/`) sits in `abyss_edge_room.tscn` with `Marker3D` children as places.
  `RoomWorld.load_layout` calls its `build()` on every room load, before it collects the gathering spots. When a recipe needs
  more than the places hold at two each, the spots give more: nothing is ever left out.
- A spot's node name holds what it gives, so a run saved in the room before a recipe change does not mark the new recipe's
  spots as gathered.

Rejected: spots placed by hand with a test that fails when the recipes outgrow them (needs a fix at every recipe change), and
topping up only what the pantry lacks (the room would change with the pantry, and most ingredients spoil every night anyway).

> Amended 2027-01-02 by ADR `every-monster-drops-its-own-ingredient-and-substance-is-no-longer-an-item`: the spots hold the whole
> recipe again, no Substance is left out and the guard drops no minimum.

## Consequences

- Adding, removing or retuning recipes needs no change in the dungeon. "Cheapest" means fewest ingredients, not lowest price.
- If the cheapest recipe ever needs a rare ingredient or substance, the first room gives it away.
- Every run gathers one cheapest batch more (a plain bun: 2 flour, 1 sugar) than the counts in ADR
  `dungeon-balance-targets-a-first-boss-win-around-day-6`.
- A recipe with a single ingredient unit gives a single spot.

Amended 2026-12-24 by ADR `ingredients-have-a-rarity-and-gathering-spots-roll-them-by-room-depth`: the spots supply
everything but the recipe's Substance, which comes from fights only; the room's guard drops at least that much.
