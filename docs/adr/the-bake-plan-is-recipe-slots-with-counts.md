---
type: Architecture Decision Record
title: The bake plan is recipe slots with counts
description: 'Tonight''s bake plan is 3 recipe slots (BakerySettings.plan_slots, +1 per BakeryUpgrade.extra_plan_slots: the Second Oven), each one recipe with a pastry count; one plus is one pastry and takes the recipe''s ingredients once; night slots, slot_cost, base_yield and batches are gone; leftovers still spoil'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T19:10:18Z
status: stable
lifecycle: accepted
deciders: []
---

# The bake plan is recipe slots with counts

## Status

Accepted

## Context

The night shift plan (Night Shift SDD 11) filled the eight time slots of a night with batches: each recipe had a
`slot_cost` and a `base_yield`, a batch took the recipe's ingredients once and yielded `base_yield` pastries, and a
night clock / rune ring showed the slots. The Trello card "Balance amounts and prices of pastries" (sections 1, 2, 7)
removes all of it: time slots only existed to stop unlimited baking, and the dungeon haul (Substance from fights,
ingredients by depth) limits baking now. PRD `bake-plan-slots`.

## Decision

- The plan is N recipe slots: `BakerySettings.plan_slots` (3) plus the summed `BakeryUpgrade.extra_plan_slots` of the
  owned upgrades (`BakeryModifiers.extra_plan_slots`, read through `DayCycle.plan_slots()`). The Second Oven is
  switched on with `extra_plan_slots = 1`.
- A slot is a `PlanSlot` (recipe, count). One pastry takes the recipe's `ingredients` once; `RecipeData.slot_cost` and
  `base_yield`, `NightConfig` (`data/night_shift/night_config.tres`), `NightClock`, `SlotRunes` and `ShiftPlanner` are
  deleted. The node-free `BakePlanner` (`features/bakery/logic/`) holds the rules: plus refused when the pantry left
  after the plan cannot cover one more, minus at 1 empties the slot, a recipe in one slot only, slots keep their places.
- `ShiftPlan` (handed to Pastry Time through `GameState.pending_shift`, never saved) becomes the filled slots. The
  results keep one `YieldLine` per slot: base = count, the grade bonus `max(1, round(count * bonus))` on top (a bridge
  until the per-slot timing bars), plus `BakeryModifiers.extra_pastries_per_slot` (the switched-off Stand Mixer's
  placeholder effect, renamed from `extra_yield_per_batch`).
- Leftover ingredients still spoil after Pastry Time (owner decision), so the Fridge keeps its meaning.
- The "bake more?" confirm popup is removed: with no time limit it would show on almost every plan.

## Consequences

- No save change: the plan is never saved and upgrade ids are unchanged.
- Recipe amounts are now per pastry. The old per-batch amounts are kept as placeholders, so a pastry costs what a
  batch of 2 to 4 cost; the economy simulation of the final balancing PR sets amounts, prices and the Second Oven's
  price.
- `RecipeSupply.cheapest` no longer filters by night slots.

> Amended 2026-12-25 by ADR `the-bakery-economy-is-tuned-by-a-day-by-day-simulation-of-three-player-profiles`: amounts and prices per pastry are set by the economy sim;
> the Second Oven costs 150. Measured, a fourth slot earns nothing (guests and Substance limit a day, never the number of
> recipes), so its price is a placeholder until the oven gets a reason to exist (see that ADR).
