---
type: Architecture Decision Record
title: Dungeon rooms as 3D scenes with billboard placeholders
description: Each dungeon room is a designer-authored 3D layout scene hosted by RoomWorld; a DungeonRoomCatalog resource maps node kinds to layouts; entities are billboard placeholders.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T11:44:52Z
status: stable
lifecycle: accepted
deciders: []
---

# Dungeon rooms as 3D scenes with billboard placeholders

## Status

Accepted

## Context

The Explorable Abyss SDD asks for a walkable dungeon. The owner chose real 3D (flat ground, fixed tilted perspective camera, billboard sprites) so art can later be dropped in per entity. Rooms must be designer-authored without code (project architecture rules 4 and 5), and the project has no art yet.

> Update: only the edge, prologue and final rooms are still hand-made scenes (`data/dungeon/unique_rooms/`); the other rooms are stitched at run time and the room catalog below was deleted (ADR `room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe`).

## Decision

- A room is a layout scene (`RoomLayout` root, `features/dungeon/world/room_layout.tscn` as base) in `data/dungeon/rooms/`: ground, wall blocks, and placed entity prefabs with exported tunables: `WorldEnemy` (encounter, role OPTIONAL/GUARD/BOSS, `door_slot`, `optional_slot`), `GatheringSpot` (label, yields, presses), `ExitDoor` (slot), `Pentagram`, `Centrepiece` (perk kind), plus spawn markers. Every entity is its own scene and script.
- `DungeonRoomCatalog` (`data/dungeon/room_catalog.tres`) maps a `MapNodeData` to a layout: `combat_room`, `final_room`, `campfire_room`, `cauldron_room`, `altar_room`; `scene_for(node)`.
- `RoomWorld` (`room_world.tscn`, Node3D) is the host-facing API: it owns the witch (keyboard), Obi (follows), `FollowCamera`, light and the current layout. Signals: `encounter_triggered`, `door_entered`, `pentagram_entered`, `centrepiece_used`, `gathered`. Calls: `load_room(layout, node, next_nodes, settings)`, `set_exploring`, `frame_fight`, `release_camera`, `make_combat_stage`, `finish_fight`; test calls `trigger_encounter`, `harvest`, `enter_door`, `use_centrepiece`, `enter_pentagram`, `teleport_witch`, `get_rules`. The world never moves by itself and never routes scenes.
- Room rules are node-free (`RoomRules`, `GatherSpotState` in `features/dungeon/logic/`): enemy registry, door and pentagram gating, grace period, first-touched encounter pick.
- Per-node encounter overrides: `MapNodeData.guard_encounters` (index = exit door slot, index 0 of the final node = the boss) and `optional_encounters` (index = optional enemy slot). A missing index or null entry keeps the layout's default encounter. `load_room` hides doors beyond the number of outgoing links.
- All visuals are `PlaceholderBillboard`s: a `Sprite3D` billboard with an image painted in code (shape, eyes, name label), so the placeholder rule of `placeholder-visuals-artview` holds in 3D. Keyboard actions `move_*`, `interact`, `toggle_map` live in the Input Map.

## Consequences

A designer adds or edits a room by editing a layout scene and, for a new kind, setting a catalog field; per-node variation needs only the override arrays. Real art replaces a billboard's texture without touching rules. Controllers are not supported yet (only the Input Map needs new bindings, the card overlay needs work). The world is tested through its API and node-free rules, not through pixels.
