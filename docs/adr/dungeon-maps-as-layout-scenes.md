---
type: Architecture Decision Record
title: Dungeon maps authored as layout scenes
description: Hand-made dungeon maps are DungeonLayout scenes with MapMarker children edited in the 2D editor and converted to DungeonMapData at load; levels are computed from links; DungeonMapData stays the runtime contract for future procedural maps.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T17:24:01Z
status: stable
lifecycle: accepted
deciders: []
---

# Dungeon maps authored as layout scenes

## Status

Superseded for the dungeon by `dungeon-maps-are-generated-from-the-run-seed` (the layout scene, `DungeonLayout` and `MapMarker` are gone; the prologue builds its one-room map in code).


Accepted. Amended by `dungeonrun-host-owns-the-run-state-for-the-whole-run`: `MapMarker` no longer has `encounter` or `drops` (it has `guard_encounters` and `optional_encounters` overrides), and the runtime scene is `DungeonRun`, which shows the map only as a read-only overview; `DungeonMap` is removed. Authoring, level computation and `DungeonMapData` are unchanged.

## Context

Designers had to edit the map as a nested resource list in the Inspector: positions typed as pixels, links typed as id strings, a 1-5 level field, no preview and no warnings; tests locked the exact layout. The map will later be procedurally generated, so the editing tool should stay simple and must not become the runtime contract.

## Decision

- A hand-made map is a scene whose root is `DungeonLayout` (`features/dungeon/layout/`) with one `MapMarker` child per stop: drag markers in the 2D editor, the node name is the id, `next` picks the reachable markers, and `kind`, `is_final`, `encounter` and `drops` are Inspector fields. Both scripts are `@tool`: the editor draws the markers and arrowed links and shows `DungeonMapData.validate()` problems as configuration warnings.
- `DungeonLayout.build(scene)` / `to_map_data()` converts the scene into the existing `DungeonMapData`, which stays the only thing a run uses. `DungeonMap` takes `layout` (the shipped map is `data/dungeon/abyss_map.tscn`) or, when set, ready-made `map_data` (where a generator plugs in).
- `MapNodeData.level` is computed from the links (`DungeonMapData.compute_levels()`, longest route from a start); start nodes are the nodes no link points to. `validate()` also reports loops, unreachable nodes and maps without a start.
- `MapMarker.next` is typed `Array[Control]` (not `Array[MapMarker]`): a script referencing its own class in an exported array leaks at exit in Godot 4.7.
- Map tests check that any map is playable (validates, starts with a combat, every route ends in a final combat, drop rules and the plain-bun guarantee), not the exact SDD 8.1 shape.

## Consequences

Redesigning the dungeon needs no code and no test edits as long as the map stays playable. The SDD 8.1 shape (five levels, 3 combats + 2 perks per route) is no longer enforced by tests. A procedural generator only needs to produce `DungeonMapData` (fill nodes, call `compute_levels()`). Adding a new kind of stop still needs code (label, colour, scene).
