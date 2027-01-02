---
type: Architecture Decision Record
title: A recipe takes one unit of one ingredient and only the Dream Cake mixes
description: Every ingredient has one recipe and one unit of it bakes one pastry; prices follow the ingredient's rarity (2-4, 5-8, 10-14); the Dream Cake stays the one mixed recipe, without Substance
tags: []
generated:
  by: arkouda/0.8.0
  at: 2027-01-02T10:00:36Z
status: stable
lifecycle: accepted
deciders: []
---

# A recipe takes one unit of one ingredient and only the Dream Cake mixes

## Status

Accepted (PRD `ingredients-from-monsters`, Trello 177). Amends
`a-recipe-appears-once-the-pantry-covers-one-pastry-and-recipes-take-one-ingredient-besides-substance`.

## Context

Ingredients now come from monsters (ADR `every-monster-drops-its-own-ingredient-and-substance-is-no-longer-an-item`). Recipes took three or four units and Substance, so the worth of one drop was hard to
see. The owner wants one recipe per ingredient variant and one ingredient for one pastry.

## Decision

- Each of the 19 ingredients that monsters drop has exactly one recipe of its own, which takes one unit of it. A rarer variant of an ingredient has
  its own, dearer recipe.
- Prices follow the rarity: common 2 to 4 Obols, uncommon 5 to 8, rare 10 to 14. Common pastries have wide bars in
  Pastry Time, rare ones narrower and quicker ones.
- The Dream Cake stays the one recipe that mixes: 2 Cursed Wisps and 2 Glowing Mushroom, without its Substance. It stays active and
  as reachable as before until it becomes a chest recipe.
- The Substance Souffle becomes the Cobweb Souffle, the Cobweb Sugar recipe (`RenamedIds` maps the id).
- The appearance rule is unchanged: a recipe appears once the pantry covers one pastry of it, so now with the first unit.

Rejected: several recipes per ingredient (the owner prefers enchanting one recipe over choosing between many).

## Consequences

- Finding an ingredient is finding a recipe: the first unit of each makes its recipe appear at the next opening of the book.
- One ingredient bakes three to four times as many pastries as before. Prices are placeholders; no balance round was done.
- The first room's supply (the cheapest recipe, rounded up to 3 units) bakes three Plain Buns without a fight.
- A new ingredient needs a recipe in the same change; a data test checks it.
