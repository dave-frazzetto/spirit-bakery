---
type: Architecture Decision Record
title: The final room is stitched around one boss section only the final node may hold
description: The boss's place (a long corridor and a round arena, built by hand; boss, pentagram, his fight) is a section with the role boss only; the generator offers it to the final node and to nothing else, the plan check proves it, and n6_final loses its hand-made room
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

## Amendment: one hand-made place, a long corridor into a round arena

The four generated-looking halls (`boss_hall_n/e/s/w`) are replaced by **one** scene, `boss_sanctum.tscn`, decorated by hand
(owner's wish: the last place must feel unique). The rest of the final room (entry, shop, well, optional fights) stays generated and
joins at its one socket.

- **Shape.** A corridor 6 m wide and 60 m long runs north into a round arena 28 m across. It is entered from the south only, so the
  way to the boss always runs up the screen. No fight but the boss, no gathering spot, no slot for a random prop.
- **It keeps its distance.** `SectionData.margin` is ground no other section may take (not past the socket), and the boss leg is
  placed first, while there is room. Over 600 maps: 1.10 attempts on average, 3 at most, none failed (before: 1.11, 3, none).
- **Round on the square grid.** The plan, the fights and the lint keep reading 1 m rects: `RoundFloor` gives the rows and wall
  blocks for a radius, `round_arena.tscn` holds them. Only what is *drawn* follows the circle: ground, lip, band, plants, fog
  and far wall row; and a smooth ring of collision stands a hair before the blocks. Rejected: polygon floors everywhere (every
  rule would change for one room) and showing the 1 m steps (it looks like stairs).
- **The parasite rises along the corridor.** `InfectionSettings` climbs over `boss_radius` (70 m) to `boss_full_radius` (the whole
  arena), the floor's squares too (`floor_beside_boss`), and only inside the boss section: a generated room beside the corridor
  keeps its level's share.
- **Markers for what follows.** `BossPlaces` marks the corridor's ends, the arena's middle, pentagram and boss; `BossApproach`
  (node-free) says how far along she is. Nothing reads the progress yet.

## Consequences

- Only the edge and the prologue are hand-made now; there is still no hand-made fallback (a final room that fails its checks
  retries up to `max_attempts` seeds like every room).
- The boss fight is data in one place. A second boss section (another boss, another hall) is a new scene with the role
  `boss`; the generator picks among them by weight.
- A saved run's fingerprint includes the final table and the library version, so existing saves are dropped once.
- The pentagram and the boss are placed by hand in the section's `Places` folder: the pentagram in the arena's middle, the boss on it
  (since 2026-12-31 he rises out of it: `the-boss-is-summoned-by-pressing-the-pentagram`; before, he stood 4 m before it).
- Changing the arena's size is a run of `tools/rooms/build_round_arena.gd` and a move of the corridor.
