---
type: Architecture Decision Record
title: Bakery recipe book resource and node-free crafting
description: A RecipeBook resource (data/recipe_book.tres) orders recipes and ingredients for the bakery UI; crafting rules are the node-free Crafting class, atomic through GameState.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T13:49:18Z
status: deprecated
lifecycle: superseded
superseded_by: night-shift-planning-slots-reservation-and-spoilage
deciders: []
---

# Bakery recipe book resource and node-free crafting

## Status

Superseded by `night-shift-planning-slots-reservation-and-spoilage` (crafting replaced by night shift planning; the RecipeBook resource stays).

## Context

The recipe panel must list all recipes in a designer-controlled order, and the inventory panel all seven ingredients including ones the player has none of. A folder scan gives no order and the data-files test scans data/recipes.

## Decision

`RecipeBook` (core/data_types/recipe_book.gd) holds ordered `recipes` and `ingredients`; the instance lives at `data/recipe_book.tres` (outside data/recipes so the folder-scan test still sees exactly four recipes). `Crafting` (features/bakery/logic/crafting.gd) holds the node-free rules (`required`, `missing`, `can_craft` on plain dictionaries) and `craft`, which removes the bundle atomically via `GameState.remove_ingredients`, adds one crafted good and emits `EventBus.good_crafted`. Panels are separate sub-scenes (RecipePanel with RecipeRow, InventoryPanel) that refresh on `EventBus.ingredients_changed`; the Craft button is only enabled when affordable.

## Consequences

Designers reorder or add recipes by editing one resource. Rules are unit-testable without nodes. The bakery depends on `core/` and `data/` only.
