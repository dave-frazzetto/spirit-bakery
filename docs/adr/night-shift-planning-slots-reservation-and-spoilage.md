---
type: Architecture Decision Record
title: 'Night shift planning: slots, reservation and spoilage-enforced shift limit'
description: The planner reserves ingredients against 8 slots, the plan waits in GameState.pending_shift, the results screen consumes it once, every leftover spoils to the compost and the table locks until a dungeon run ends.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-01T13:10:44Z
status: stable
lifecycle: accepted
deciders: []
---

# Night shift planning: slots, reservation and spoilage-enforced shift limit

## Status

Accepted

## Context

The night shift (PRD `night-shift`, SDD 11) replaces instant crafting with a planned batch list under a slot budget.
The plan has to survive a scene change into the rhythm game, the player may quit the rhythm game without losing
anything, and only one shift may happen per dungeon trip. The previous `Crafting` class and its
`EventBus.good_crafted` signal no longer have a caller.

## Decision

- `ShiftPlanner` (node-free, `features/bakery/logic/`) works on a snapshot of the pantry and `NightConfig.total_slots`:
  each batch takes `RecipeData.slot_cost` slots and reserves its ingredients; `block_reason` explains greyed recipes
  (`slots` or `ingredients`), `could_add_more` drives the confirm popup. Planning never touches `GameState`.
- Pastry Time stores `planner.plan()` (a `ShiftPlan`) in `GameState.pending_shift` and routes to `pastry_time`; the
  ingredients stay in the pantry until the shift is over. Abandoning clears the pending plan and consumes nothing.
- The rhythm scene stores a `ShiftResult` in `GameState.last_shift_result`; the results screen's `_ready` calls
  `NightShift.apply` (consume on results open): it computes the yield lines, removes the reserved ingredients once,
  adds the pastries, spoils every remaining ingredient into `GameState.compost`, sets `shift_locked` and clears the
  pending plan. A result applies once (`applied` guard).
- One shift per dungeon run is enforced by spoilage plus `GameState.shift_locked`: `GameState` clears the lock on
  `EventBus.run_ended` (win, defeat or abandon). While locked the panel opens read-only with Obi's note.
- `compost` and `shift_locked` are saved with the game; `pending_shift`, `last_shift_result` and the calibration
  offset are session only.
- `Crafting`, its test and `EventBus.good_crafted` are removed.

## Consequences

- Quitting or crashing mid-song loses nothing; the inventory changes in exactly one place, which the tests cover.
- The results screen must be the only way out of a finished song (it is: the rhythm scene routes there).
- The pantry is always empty after a shift, so the dungeon is the required source of ingredients.
- Supersedes the crafting part of `bakery-recipe-book-crafting` (the RecipeBook resource is kept).
