---
type: Architecture Decision Record
title: Substance as a non-spoiling ingredient and rewards by tier
description: Substance is an ingredient with spoils=false awarded per won encounter; guard fights offer no commons and a depth-scaled rare chance; rarity MEDIUM renamed UNCOMMON.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T11:44:52Z
status: deprecated
lifecycle: superseded
superseded_by: every-monster-drops-its-own-ingredient-and-substance-is-no-longer-an-item
deciders: []
---

# Substance as a non-spoiling ingredient and rewards by tier

## Status

The guard reward tier is replaced by [reward-rarity-by-map-depth-for-every-fight-and-the-shop](reward-rarity-by-map-depth-for-every-fight-and-the-shop.md).


Superseded by `every-monster-drops-its-own-ingredient-and-substance-is-no-longer-an-item` (2027-01-02): Substance is no longer an item.

## Context

The SDD introduces substance, a currency-like drop from the abyss, and wants guard fights to be rewarding without flooding the deck with commons. Night shift spoilage (`night-shift-planning-slots-reservation-and-spoilage`) spoils every leftover ingredient, which would eat substance. The rarity tier in the data was named `MEDIUM`, which did not match the design's "uncommon".

## Decision

- Substance is an `IngredientData` (`data/ingredients/substance.tres`, id `substance`, listed in the recipe book) with the new field `spoils: bool = true`, false here. `GameState.spoil_all_ingredients(keep)` skips the ids in `keep`; `NightShift.apply` passes the non-spoiling ingredient ids from the recipe book. Exactly one placeholder high-value recipe uses substance.
- `EncounterData.substance_reward` (default 1) is awarded on every win of that encounter, to `GameState` (id from `DungeonSettings.substance`) and to the run's record for the summary.
- `RewardGenerator.generate_offer(tier, depth, rng)`: `Tier.NORMAL` keeps the old behaviour; `Tier.GUARD` never offers a common, each slot is rare with chance `clamp(guard_rare_chance_base + guard_rare_chance_per_level * (depth - 1), 0, guard_rare_chance_max)`, otherwise uncommon, no duplicates, falling back to the other non-common tier when one runs out. The three numbers live in `RewardPool`. Guards and the boss use GUARD with `depth = MapNodeData.level`, optional enemies NORMAL. Skipping an offer never affects substance.
- `CardData.Rarity.MEDIUM` is renamed `UNCOMMON` everywhere (`RewardPool.uncommon_weight`, tests, docs); the CSV importer still accepts "medium" as an alias.

## Consequences

Substance survives the night shift and accumulates across runs until a recipe spends it. Any future ingredient can opt out of spoiling in data. Old `.tres` files that used the `medium` enum or `medium_weight` were migrated in the same change. Reward numbers are tunable data and are not asserted by tests.
