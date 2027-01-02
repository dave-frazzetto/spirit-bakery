---
type: Architecture Decision Record
title: A recipe appears once the pantry covers one pastry and recipes take one ingredient besides Substance
description: A recipe is known once the pantry covers one pastry of it (or it already appeared, then for good); every recipe takes one ingredient besides Substance except the Dream Cake (a legendary and a rare one); the top ingredient rarity is Legendary; Larva Milk makes the Larva Milk Custard
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-25T09:09:22Z
status: stable
lifecycle: accepted
deciders: []
---

# A recipe appears once the pantry covers one pastry and recipes take one ingredient besides Substance

## Status

Accepted

## Context

Two Trello bug cards. A recipe appeared in the spell book because every ingredient it needs had been found once, while
the pantry held too little to bake it: a "new" recipe that cannot be used. And recipes were too complex for a first
book: four of the five took two or three ingredients besides Substance. The owner asks for one ingredient besides
Substance, at most one recipe with two (one of them rare), an ingredient rarity of common / uncommon / rare / legendary,
and one place to tune it.

## Decision

- `RecipeDiscovery.is_known(recipe)`: true when the recipe has already appeared (`GameState.recipes_seen` has it) or
  when `GameState.ingredients` covers one pastry of it now (`pantry_covers`; Substance counts like any ingredient). A
  recipe that appeared never disappears, whatever the pantry holds later. Amends ADR
  `recipes-unlock-from-discovered-ingredients-tracked-per-save`: `discovered_ingredients` now only drives the dungeon's
  first-time reveal and the book's pantry strip. The save keeps its shape (no `SAVE_VERSION` bump).
- A recipe covered in the pantry but not opened in the book before the ingredients are gone is not known: only the
  appearance makes it permanent.
- Recipes, per pastry: Plain Bun 3 Ghostwheat + 1 Substance; Bat-wing Biscuits 3 Deep Cave Bat Wings + 1; Toad-eye Tart
  3 Toad Eyes + 2; Substance Souffle 3 Cobweb Sugar + 4; Dream Cake 2 Cursed Wisps + 2 Glowing Mushroom + 3. Prices are
  unchanged. A data test keeps the rule: at most one recipe mixes ingredients besides Substance, and it needs one that
  is rare or rarer.
- `IngredientData.Rarity.EXOTIC` becomes `LEGENDARY` (same value) and `IngredientDepthRow.exotic` becomes `legendary`.
  An ingredient's rarity is set on its own file; how often each rarity is found stays tuned in the one existing file,
  `data/dungeon/ingredient_drop_settings.tres` (weights per rarity by map level).
- No recipe took Larva Milk after this change, so it was not gathered. Amended the same day at the owner's request: the
  Larva Milk Custard (3 Larva Milk + 2 Substance, 5 Obols) brings it back to the gathering spots and the garden.

> Amended 2027-01-02 by ADR `a-recipe-takes-one-unit-of-one-ingredient-and-only-the-dream-cake-mixes`: recipes take one unit of one
> ingredient and no Substance. When a recipe appears is unchanged.

## Consequences

- Every recipe in the book could be baked at least once when it appeared.
- A save made under the old rule loses from its book only recipes known but never shown yet; they come back once
  the pantry covers them.
- Recipes are cheaper in ingredients at the same prices, so the bakery probably earns a little more. The economy sim was
  not re-run; the numbers in `docs/balance/economy.md` are from before this change.
- Uncommon spots give Deep Cave Bat Wings or Larva Milk, equally often.
