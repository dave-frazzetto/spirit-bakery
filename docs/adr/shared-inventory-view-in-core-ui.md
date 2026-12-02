---
type: Architecture Decision Record
title: Shared inventory view in core/ui for the pantry and the dungeon
description: The pantry's inventory panel moves to core/ui as InventoryView, used by the bakery pantry and by the dungeon's I overlay (a DungeonRun INVENTORY state that pauses exploring like the map), with run gains marked from RunState.gains_by_ingredient.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T14:56:51Z
status: stable
lifecycle: accepted
deciders: []
---

# Shared inventory view in core/ui for the pantry and the dungeon

## Status

Accepted

## Context

Quality-of-life SDD (`SDDs/5_quality_of_life.md`): the abyss exploration mode needs an inventory opened and closed with `I`.
Ingredients and substance already go to `GameState` the moment they are gathered or won (PRD `explorable-abyss`), so the
inventory can show everything owned; the run's gains live in `RunState` (`gained`, `substance_gained`). The bakery pantry
already had an inventory panel, but it lived in `features/bakery` and extended `BakeryPanel`, and a feature may not load
another feature's scene.

## Decision

- The pantry's panel moves to `core/ui/inventory_view.tscn` as `InventoryView` (self-contained: Close button, `closed`
  signal, refresh on `EventBus.ingredients_changed` / `crafted_goods_changed`). The bakery instances it as before; its look
  and behaviour are unchanged. `set_run_gains(gains)` optionally adds a "+N this run" line under an ingredient.
- `RunState.gains_by_ingredient(substance_id)` (node-free, unit tested) merges the run's drops and substance per ingredient id.
- `DungeonRun` gets an `INVENTORY` state handled like `MAP`: `toggle_inventory()` opens it only while exploring (not
  during a fight, reward, perk overlay, the map or the deck overlay); `RoomWorld.set_exploring(false)` pauses the world;
  the `inventory` input action (I) toggles it and `ui_cancel` (Esc) or the Close button closes it. The HUD hint lists `I`.
- The word stays "substance" (the "parasite goo" rename is not done now).

## Consequences

- One inventory scene to restyle for both places; `features/bakery/inventory_panel.*` is gone and `BakeryPanel` now
  serves only the planning and compost panels.
- The dungeon inventory is read only; using items in the abyss would be a new decision.
- `project.godot` gains one input action (`inventory`).
