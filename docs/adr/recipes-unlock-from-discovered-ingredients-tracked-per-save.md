---
type: Architecture Decision Record
title: Recipes unlock from discovered ingredients tracked per save
description: GameState stores the discovered ingredient ids and per-recipe seen state; a recipe is known when all its ingredients are discovered (derived); old saves without the keys load with everything discovered, no version bump
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T16:46:52Z
status: stable
lifecycle: accepted
deciders: []
---

# Recipes unlock from discovered ingredients tracked per save

## Status

Accepted

## Context

Trello card "Balance amounts and prices of pastries" (sections 3 and 6): a new game starts with an empty recipe book, a
recipe appears once all of its ingredients have been found, newly unlocked recipes appear one at a time with a "new"
mark until looked at, and the first time an ingredient is found the dungeon shows a reveal. Old saves must load with
everything discovered. The save format is strict (ADR
`strict-save-format-versioning-a-mismatch-or-a-missing-resource-discards-the-save`): a version mismatch discards the
save, which would throw away the owner's game for a purely additive change.

## Decision

- `GameState.discovered_ingredients: Array[StringName]` is the only stored discovery fact. `GameState.add_ingredient`
  and `add_ingredients` mark every id added with a positive amount and emit `EventBus.ingredient_discovered(id)` once
  per id, after `ingredients_changed`. Every source (gathering, Substance from fights, debug, garden) goes through
  them, so no caller has to remember discovery.
- Whether a recipe is known is derived, never stored: `RecipeDiscovery.is_known(recipe)` (node-free, `core/day/`) is
  true when every ingredient of the recipe is discovered. Changing a recipe's ingredients in data changes what is known
  at once.
- `GameState.recipes_seen: Dictionary[StringName, bool]` holds only the book's presentation state: absent = its
  appearance has not played, false = shown with the "new" mark, true = looked at. The book plays the appearance of
  every known recipe absent from it (`RecipeDiscovery.due`), one at a time, then `announce`s it.
- The codec writes both keys. A save without them (written before this change) loads with every ingredient
  discovered and every recipe seen, so nothing animates and nothing disappears; unknown ids are dropped quietly. No
  `SAVE_VERSION` bump.
- The dungeon queues the reveals of `ingredient_discovered` and plays them, one at a time, only once the witch is
  exploring again and the gathered icons have landed (a new state `DISCOVERY` pauses the room). The reveal is
  presentation only: a quit during it loses the animation, not the discovery.
- Debug end game and Jump to day (from day 2) discover everything quietly (`RecipeDiscovery.discover_all_quietly`).

> Amended 2026-12-25 by ADR `a-recipe-appears-once-the-pantry-covers-one-pastry-and-recipes-take-one-ingredient-besides-substance`: a recipe is known once the
> pantry covers one pastry of it, or once it has appeared in the book; discovered ingredients no longer decide it.

## Consequences

- A new recipe that only uses discovered ingredients is known at once on every save (it still appears with its
  animation on the next book opening).
- Discoveries made in a fight that ends the run (the boss, a lost fight) are kept but their reveal does not play.
- Debug "Fill pantry" discovers every ingredient, which is a quick way to see the recipes appear.
- The planner only offers known recipes; the Pastry Time and the cafe are unaffected (they work on what was baked).
