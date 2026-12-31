---
type: Product Requirements Document
title: Combat rooms with hidden features
description: Every dungeon node after the abyss edge becomes a large combat room with several fights; campfire, cauldron, altar and shop features hide deep inside, hinted only by the gate icon.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-15T20:45:48Z
status: stable
lifecycle: approved
owner: []
decisions:
  - promised-features-are-hidden-in-combat-rooms-at-a-featurespot-from-the-node-kind
  - bones-as-run-currency-and-shop-as-a-perk-node
---

# Combat rooms with hidden features

## Status

Approved

## Problem

Every node of the abyss after the edge is a small room with one guard and, at the perk nodes, a visible centrepiece (campfire, cauldron, altar, shop). Exploring has nothing to find and the map's promise of a perk costs no effort. The dungeon should be a place to explore and fight in, with the perk a reward the player has to look for.

## Approach

Every node except `n0_edge` becomes a large hand-built combat room (`MapNodeData.room`), with several fights (guards plus optional enemies) and its own layout. The map shape, links and node kinds stay (CAULDRON / CAMPFIRE / ALTAR / SHOP), so gate icons, saves, shop stock and story beats keep working. A perk node's old centrepiece is placed hidden at a `FeatureSpot` chosen from the node kind (ADR `promised-features-are-hidden-in-combat-rooms-at-a-featurespot-from-the-node-kind`).

## Requirements

- FR-1 Every abyss-map node except `n0_edge` (untouched) sets its own room layout (`MapNodeData.room`); a check asserts it. The old campfire / cauldron / altar / shop / combat / final rooms stay, the catalog is unchanged.
- FR-2 The map keeps its 12 nodes, 7 levels, links and kinds. No `SAVE_VERSION` bump.
- FR-3 One door per link, each with its own guard, spread across the room. At the spawn (desktop base size, walls ignored) no door, guard or feature is inside the game camera frustum.
- FR-4 A perk node's centrepiece (cauldron, campfire, altar, shop) is hidden at a `FeatureSpot` picked from the node kind. The feature is deep: at least one tunnel and one branch lie between the spawn and it.
- FR-5 In about half the feature rooms an optional enemy physically blocks the only way to the feature; some blockers also stand on an exit route (mixed).
- FR-6 Fights per room, guards as one plus optionals: level 2 about 4, level 3 about 5, level 4 about 6, levels 5-7 about 7 (3..7, growing with depth). Encounters are new `.tres` combos of existing enemies along the depth ramp, many optionals are a single enemy, no repeat inside a room. `mite_duo` (a copy of `mite_pair`) is deleted.
- FR-7 The gate icon is the only hint of a feature: no HUD reminder.
- FR-8 A used centrepiece greys out; the spent state is restored on Continue. Blockers, wells and gathering follow the room's layout.
- FR-9 The final room: the boss comes out of the pentagram when it is used, no feature, always a well.
- FR-10 Sacrificial wells stand in about half of the 11 rooms.
- FR-11 A feature room keeps its old special gathering spot next to the feature (shop: sugar jar; the others: flour / mushrooms / candles as in the old perk room), plus bushes, trees and barrels with at least one spot near the spawn.
- FR-12 `MapNodeData.has_fights()` is true for every node. The route sim, combat run sim, playthroughs and the soft-lock test fight in every room and use the feature.
- FR-13 The FR-34 yardstick (route sim) counts every room on a route. No number is retuned in this slice.
- FR-14 Continue always puts the witch at the room's spawn point, as today.
- FR-15 Ships as one slice and one PR.

## Non-Goals

- Fog of war and the minimap (out of scope).
- Retuning any enemy, card or setting number; the owner runs balancing.
- Changing `n0_edge`, the map graph, the node kinds or the perks' behaviour.
- Removing the old special room scenes or changing the catalog.

## Success Metrics

- Every node except `n0_edge` sets its own room (checked by a test); every room reaches its doors and its feature in the walkthrough and soft-lock tests.
- No door, guard or feature is in the camera frustum at the spawn.
- A route's fight count rises with depth, within 3..7 per room.
- Saves from this slice load without a version bump and Continue resumes at the spawn with a spent feature still grey.

## Open Questions

- Retuning enemy numbers for the longer routes is left to the owner (route sim yardstick).
