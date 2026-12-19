---
type: Architecture Decision Record
title: The final room is stitched around one boss section only the final node may hold
description: The throne dais (boss, pentagram, fixed Brood Queen fight) is a section with the role boss only; the generator offers it to the final node and to nothing else, the plan check proves it, and n6_final loses its hand-made room
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T19:42:27Z
status: stable
lifecycle: accepted
deciders: []
---

# The final room is stitched around one boss section only the final node may hold

## Status

Accepted. Extends `room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe` (PRD `stitched-room-interiors`) and
`generation-parameters-live-in-one-settings-file-by-room-scenario-and-progression`.

## Context

After the first slices every room was generated except the edge of the abyss, the prologue and the final room
(`room_n6_final.tscn`, a 600-line hand-made scene). The final room is the one room with a fixed destination: the
pentagram, guarded by the Brood Queen, which ends the run. It was the same on every run.

## Decision

- **The boss section.** The throne dais is cut out of the final room as a section (`boss_hall_n/e/s/w`, one per side the
  6 m socket faces: sections are never rotated). It holds the `Pentagram`, the one `WorldEnemy` with role BOSS, and the
  boss fight itself (the encounter is set on that enemy, so the section names its own boss, not the map node), four
  pillars and a barrel. Its role is `boss` and only `boss`.
- **Final only.** `RoomGenerator.generate(..., final)` drops every section with the role `boss` from the pool unless the node
  is the final one (`MapNodeData.is_final`, passed by `RoomPlanner`); in the final room it adds a `boss` leg: connectors
  with a hub on the way (as for a feature), ending in the hall, which must be at least `boss_min_depth` sections deep and
  hidden from the first view. The role is exclusive and `SectionLint` enforces it: a boss section has exactly one boss
  with an encounter, exactly one pentagram and no other role, and no other section may hold a boss or a pentagram.
- **Proved at every load.** `RoomPlanCheck` reports a boss section in any room but the final one, a final room without
  exactly one, no boss fight, a hall too shallow, a boss or pentagram that is unreachable, in the first view or without open
  floor around it, and a missing well when the final table says the well is certain.
- **Its own table.** `GenerationSettings.final_scenario` is the final room's rows by level (fights: the boss is one fight,
  the rest optional enemies; spots; the well chance, 1.0 as the old final room always had one; shape). Empty = the combat
  table rules it. `boss_min_depth` sits beside `feature_min_depth`.
- **The map.** `n6_final` gets `recipe = combat_room` and loses `room`, `well_spot` and its encounter arrays. The boss
  encounter lives in the section; the sims read it from the plan (`RoomPlan.boss_encounter`). `room_n6_final.tscn` is deleted.
  `DungeonMapData.validate(true)` accepts a final node that has a recipe able to place a well.

## Amendment: the final room also has a shop

`n6_final` is a SHOP node (`MapNodeData.kind`, with `is_final`), so the same machinery that gives every perk room its feature
gives the final room a last shop: the generator adds a feature leg (the chamber with the `FeatureSpot`) before the boss
leg, `RoomWorld` places the shop spirit there, `DungeonRun` opens the shop overlay and the run keeps its stock per node id.
A final node may be a combat or a shop (`DungeonMapData.validate` and the marker warning say so; a campfire, cauldron
or altar as the final stop is rejected). The well was already certain (`final_scenario` well chance 1.0, proved by
`RoomPlanCheck`). Tests build 60 final rooms of the real map and require exactly one shop spot, a well and the pentagram.
The route sim skips shops, so balance numbers do not change.

## Consequences

- Only the edge and the prologue are hand-made now; there is still no hand-made fallback (a final room that fails its checks
  retries up to `max_attempts` seeds like every room).
- The boss fight is data in one place. A second boss section (another boss, another hall) is a new scene with the role
  `boss`; the generator picks among them by weight.
- A saved run's fingerprint includes the final table and the library version, so existing saves are dropped once.
- The pentagram's placement is no longer authored by hand: it stands 3.5 m behind the boss in the hall.
