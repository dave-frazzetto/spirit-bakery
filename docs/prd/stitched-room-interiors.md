---
type: Product Requirements Document
title: Stitched room interiors
description: 'Combat and perk rooms are assembled at run time from hand-authored room sections joined at sockets by a seeded recipe; the layout is fixed per run; only the edge and the prologue stay hand-made (amended: the final room is stitched around the boss section), in `data/dungeon/unique_rooms/`.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T00:00:00Z
status: stable
lifecycle: approved
owner: []
decisions:
  - room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe
  - dungeon-doors-stand-on-the-far-wall-and-face-the-camera
---

# Stitched room interiors

## Status

Approved. Implemented in one slice (see "As built").

## Problem

Every dungeon room is one hand-built 3D scene of 300 to 800 lines (`data/dungeon/rooms/`, now only the three unique rooms in `data/dungeon/unique_rooms/`). Every run walks the same twelve rooms, so exploring has nothing new to find after the first runs. Each new room costs a full hand-authoring pass, and the rooms' parts (`RingWest`, `Fork`, `TunnelA`, `ThroneDais`) cannot be reused.

## Approach

Room interiors only. The map graph (`DungeonMapData`, 12 nodes, 7 levels, node kinds, links) is unchanged and stays hand-made. For a node that sets a recipe, the room is assembled when the node is entered: a seeded generator walks a recipe, picks designer-authored sections whose sockets fit, places them without overlap, populates the slots (doors with guards, optional enemies, the feature spot, gathering spots, a well) and hands the result to `RoomWorld` as a normal room layout. If generation fails after many rerolls, the node's hand-made room is played instead. The decision is in ADR `room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe`.

## Requirements

- FR-1 A room section is a designer-authored scene (`RoomSection` root) with ground, walls and props, `SectionSocket` markers (position, facing N / E / S / W, opening width) and a `SectionData` resource (roles, tags, weight, level range). Everything physical (footprint, sockets, doors with their guards, optional enemy slots and blockers, gathering spots, the FeatureSpot, the Spawn) is read from the scene's nodes, so it cannot drift from the metadata. Adding a section needs no code.
- FR-2 Sections sit on a 1 m grid and use a few fixed socket widths (4, 6, 8 m). They are axis-aligned and are neither rotated nor mirrored in this slice. A socket is an opening in the section's wall, so neighbours join with no cutting at run time.
- FR-3 A `RoomRecipe` resource describes a room: the roles it must contain (entry, corridor, hub, branch, feature, exits), the fight count for the node's level (about 4 at level 2, 5 at level 3, 6 at level 4, 7 at levels 5 to 7; always 3 to 7), the gathering budget and the well chance. There is one recipe family for plain combat rooms and one for perk rooms.
- FR-4 The generator is node-free (`features/dungeon/logic/`): `RoomGenerator` takes a seed, the map node, a recipe and a section library and returns a `RoomPlan` (sections with their offsets). Placement matches sections by tag, socket and depth range, rejects overlaps with a `Rect2` test on the ground plane, backtracks, and caps unused sockets with walls.
- FR-5 The room seed is derived from the run's rng seed and the node id (`hash(run_seed, node.id)`) and uses its own `RandomNumberGenerator`: the layout is fixed for the whole run, identical after Continue, new for a new run, and never disturbs the run's rewards rng. Nothing is added to the save beyond a `library_version` (FR-12).
- FR-6 A `RoomAssembler` instantiates a plan into a `RoomLayout`: door slots 0..n-1 each with exactly one guard, unique deterministic node names (`S3` for a section, `G3_Guard`, `O3_Opt1` for its enemies) so saved defeated enemies and gathering spots resolve, `RoomLayout.well_spot` set when the room has a well, encounters drawn from an `EncounterRamp` resource (level to candidate encounters, no repeat inside a room) by the generator. `RoomWorld` gains `load_layout(layout_node, node, next, settings, use_overrides)` (`load_room` instantiates a scene and calls it); a stitched room skips the node's `guard_encounters` / `optional_encounters` arrays, which belong to its hand-made room.
- FR-7 Rules every generated room obeys (they match the hand-made rooms' rules from `combat-rooms-with-hidden-features`): one used door per link with one guard each; every door on the far (north) wall, facing the camera, its room entered from the south, west or east (ADR `dungeon-doors-stand-on-the-far-wall-and-face-the-camera`); a perk node has a `FeatureSpot` and a centrepiece of its kind, hidden deep (at least one tunnel and one branch between the spawn and it); about half the feature rooms have an optional enemy as a blocker, and a blocker never seals the only way out; a gathering spot within 6 m of the spawn; no door, guard or feature inside the camera frustum at the spawn; 3 to 7 fights.
- FR-8 Every enemy slot has the open floor the fight staging needs (the clearance radius and ratio are in the `RoomRecipe`, checked by the validator), so a guard never stands in a tunnel that breaks the fight line-up.
- FR-9 Every generated room is validated before it is played: `RoomLayoutCheck`, a reachability flood fill (spawn to every door and to the feature) and a section linter (sockets on the grid, closed footprint, slot counts, unique names).
- FR-10 A room that fails validation is rerolled with a derived seed, up to a fixed number of attempts (`RoomRecipe.max_attempts`, 400). Amended after the first slice: there is no hand-made fallback; only the edge, the prologue and the final room are hand-made (`data/dungeon/unique_rooms/`), the other hand-made rooms and the room catalog were deleted. Exhausting the attempts is practically impossible; if it happens the host logs an error and ends the run, and the seeded sweep test requires zero failures.
- FR-11 `MapNodeData` gets a `recipe` field. A node with no recipe is unchanged. `n0_edge` and the prologue stay hand-made. Amended: the final room is stitched too, around the one boss section only it may hold (ADR `the-final-room-is-stitched-around-one-boss-section-only-the-final-node-may-hold`).
- FR-12 A saved run stores a `library_version`. A run saved under a different version is dropped at launch like any run that does not decode (ADR `save-scenes-validate-their-resume-data-at-launch-through-a-core-registry`), because the rooms would regenerate differently.
- FR-13 The debug menu shows the current room's seed and can force a seed or regenerate the room. `tools/rooms` can render a seed (as `shoot_room` does for hand-made rooms).
- FR-14 The existing room, route-sim, playthrough and soft-lock tests run on stitched rooms (amended: the other hand-made rooms are gone); the unique rooms keep the layout-check test. A new seeded sweep (a few hundred seeds per recipe) runs the validator and checks determinism (same seed, same plan) and the fallback rate.

## Non-Goals

- Generating the map graph, node kinds or links.
- `n0_edge` and the prologue (stay hand-made). Amended: the final room is generated.
- Rotating or mirroring sections.
- Generating the edge and the prologue: they stay unique hand-made rooms.
- Retuning enemy, card or setting numbers: each level keeps today's fight count so the route sim yardstick still holds.

## As built

- Data: `data/dungeon/sections/*.tscn` (70 starter sections written by `tools/rooms/build_sections.py`: entries, corridors, gates with a blocker, corners, hubs, the boss section (final room only; four halls at first, now one hand-made corridor and arena), chambers, door bays, feature chambers), `section_library.tres`, `encounter_ramp.tres` (read from the hand-made map's encounters per level), `recipes/combat_room.tres` and `perk_room.tres`. The real map sets a recipe on every node but `n0_edge` and the final room; those two keep their unique hand-made `room` (`data/dungeon/unique_rooms/`); the others have no `room` or `well_spot` any more.
- Code: `SectionData`, `SectionLibrary`, `RoomRecipe`, `EncounterRamp(+Entry)` (data_types), `SectionInfo`, `SectionLint`, `WalkGrid`, `RoomPlan`, `RoomGenerator`, `RoomPlanCheck`, `RoomSeed` (logic, node-free), `RoomSection`, `SectionSocket`, `RoomAssembler`, `RoomBuilder` (world).
- `RoomBuilder.build` tries the node's seeds in turn (`hash(run_seed, node id, attempt)`) until a plan passes `RoomPlanCheck`; only after `max_attempts` (400) with none passing does `DungeonRun` end the run and go home with an error (there is no hand-made room any more). The seeded sweeps in the tests count zero fallbacks.
- Saves: `SaveFile.SAVE_VERSION` is 7; a run stores `library` (`DungeonMapData.library_version()`, the highest `SectionLibrary.version` of the map's recipes) and a mismatch drops the run. Wells: `MapNodeData.can_have_well()` accepts a node whose recipe may place one.
- Debug: the debug menu's Dungeon tab shows the room's seed and rebuilds the room from a seed (`LiveRunControl.get_room_seed` / `rebuild_room`); `tools/rooms/shoot_room.tscn -- stitch <out_dir> <node_id> [run_seed]` photographs a stitched room.
- Tests: the older flow tests walk stitched rooms too (`DungeonTestSupport.load_map()` keeps the recipes; FR-14 was amended). New: `test_room_generator`, `test_room_plan_check`, `test_walk_grid`, `test_section_lint`, `test_section_library`, `test_encounter_ramp`, `test_stitched_run_save` (unit) and `test_stitched_rooms` (real data through `RoomLayoutCheck.check_stitched`, including the camera frustum).

## Slices

1. Section format: `RoomSection`, `SectionSocket`, `SectionData`, the linter, and the first sections sliced from existing rooms (their groups are already sections).
2. Generator: `RoomRecipe`, `RoomGenerator`, `RoomPlan`, `EncounterRamp`, node-free tests and the seeded sweep.
3. Assembly and hook-in: `RoomAssembler`, `MapNodeData.recipe`, `RoomPlanner`, `library_version`, the debug menu seed and the preview tool; recipes for combat and perk rooms on the real map.

## Success Metrics

- Two runs with different seeds play different layouts for the same node; one run replays the identical layout after Continue.
- The sweep passes: every node and seed builds a room, with zero failures.
- The unique rooms still pass the layout checker (`test_room_layouts`); the route sim reads the stitched plans.

## Open Questions

- How many sections the first slice needs (the sections sliced from the existing rooms may be enough for a first sweep).
- ~~The number of reroll attempts before the fallback (start at 32).~~ Settled: 400, no fallback.
- ~~Whether generating the final room is a later slice.~~ Settled: done, with a boss-only section (ADR `the-final-room-is-stitched-around-one-boss-section-only-the-final-node-may-hold`).
