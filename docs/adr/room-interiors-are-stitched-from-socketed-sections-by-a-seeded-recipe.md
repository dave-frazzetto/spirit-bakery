---
type: Architecture Decision Record
title: Room interiors are stitched from socketed sections by a seeded recipe
description: Combat and perk rooms are assembled at run time from hand-authored sections joined at sockets by a node-free generator seeded from the run seed and node id; the map graph stays hand-made and hand-made rooms are a rare fallback.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T00:00:00Z
status: stable
lifecycle: accepted
deciders: []
---

# Room interiors are stitched from socketed sections by a seeded recipe

## Status

Accepted (PRD `stitched-room-interiors`). Builds on `dungeon-maps-as-layout-scenes`, `dungeon-rooms-as-3d-scenes-with-billboard-placeholders` and `promised-features-are-hidden-in-combat-rooms-at-a-featurespot-from-the-node-kind`; none is superseded.

## Context

Each node plays one hand-built `RoomLayout` scene. The rooms already consist of sections (`RingWest`, `Fork`, `TunnelA`), but they have no sockets or metadata, so they cannot be recombined. `DungeonMapData` is documented as the contract a generator fills, but this slice leaves the map alone and generates only interiors. Rooms carry rules a generator must keep: one guarded door per link, a hidden feature, a gathering spot near the spawn, no door or guard in the camera frustum at the spawn, 3 to 7 fights, open floor for the fight staging. `RoomLayoutCheck` already checks most of them. The run's rng seed and state are saved; enemy and gathering-spot state is saved by node name; saves are not migrated.

## Decision

- **Format.** A section is a scene with a `RoomSection` root, `SectionSocket` markers (position, facing N/E/S/W, width) and a `SectionData` resource (roles, tags, weight, level range). Footprint, sockets, doors, enemy and gathering slots come from the scene's nodes (`SectionInfo.from_scene`), never from a second copy in the resource. Walls stand inside the footprint (four corner blocks and four side walls with a gap at each socket), so joined sections never share a wall line; a closed door counts as a wall. Sections are on a 1 m grid, use fixed socket widths (4, 6, 8 m), are not rotated or mirrored, and open at a socket through a gap in their own wall. They are listed explicitly in a `SectionLibrary` resource, not found by scanning a directory (web exports).
- **Algorithm.** A `RoomRecipe` (roles, fight count by level, gather budget, well chance) guides the stitching; sockets decide what fits. Placement picks a matching section per role, rejects `Rect2` overlaps on the ground plane, backtracks and caps unused sockets. Rejected: free random growth (cannot hit "feature is deep", blockers or the fight count reliably); BSP, cellular automata, drunkard's walk (generate geometry, discard the authored pieces); Wave Function Collapse (tile-level, not 20 m sections).
- **Node-free core.** `RoomGenerator` (seed, level, doors, perk, recipe) returns a `RoomPlan`; `RoomPlanCheck` proves it (overlaps, doors and guards, feature depth and branch, fights, reachability on a `WalkGrid`, a gathering spot at the spawn, the first view, enemy clearance); `RoomAssembler` turns it into a `RoomLayout`: door slots, guards, unique names, `RoomLayout.well_spot`, encounters from an `EncounterRamp`. `RoomWorld.load_layout` takes the finished layout node (a small addition next to `load_room`, which now calls it); it skips the node's encounter override arrays and uses the layout's own `well_spot`. Packing into a `PackedScene` was rejected: it needs owners on every node for no gain.
- **Determinism.** The room seed is `hash(run_seed, node.id)` with its own `RandomNumberGenerator`: fixed for a run, the same after Continue, independent of the run rng. All placement uses integer metres.
- **Validation and fallback.** A generated room must pass `RoomPlanCheck` at run time (the tests add `RoomLayoutCheck` with the real camera frustum, and `SectionLint` over every section); otherwise it is rerolled with a derived seed, up to `RoomRecipe.max_attempts` (400). Amended after the first slice: there is no hand-made fallback any more. Most seeds pass and a failed attempt costs milliseconds, so exhausting the attempts is practically impossible; if it happens the host logs an error and ends the run. The sweep test requires zero failures.
- **Hook.** `MapNodeData.recipe` selects generation; no recipe means today's behaviour. `n0_edge`, the prologue and the final room are the only hand-made rooms, kept in `data/dungeon/unique_rooms/`; the other hand-made rooms and the room catalog were deleted.
- **Saves.** `SaveFile.SAVE_VERSION` 7; the run save stores `library` (`DungeonMapData.library_version()`); a mismatch drops the run at launch (same path as an undecodable run). The flow tests walk stitched rooms: `DungeonTestSupport.load_map()` keeps the recipes.

## Consequences

- New runs get different layouts per node; the hand-made rooms of the middle nodes are gone; the section library is the only source of their layouts.
- Section authoring needs discipline: grid, socket widths, wall style, clearance. The linter enforces it.
- Editing the section library invalidates saved runs unless `library_version` is kept; during development this is accepted.
- Fight counts per level are a hard recipe rule so the route-sim yardstick stays valid; encounters move from per-node override arrays to the `EncounterRamp` for generated rooms.
- Generating the final room, the map graph, rotation or mirroring are later decisions.
- Amended by [doors face the camera](dungeon-doors-stand-on-the-far-wall-and-face-the-camera.md): a door room has its door on the north wall only, and is entered from the south, west or east.
