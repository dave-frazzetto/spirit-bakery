---
type: Product Requirements Document
title: Generated dungeon map
description: The dungeon map (the node graph of rooms a run walks) is generated from the run's seed by a node-free generator under one settings file; every route is the same length and obeys perk rules; the hand-authored map scene and the per-node encounter overrides are removed
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T21:32:11Z
status: stable
lifecycle: approved
owner: []
decisions:
  - dungeon-maps-are-generated-from-the-run-seed
  - the-dungeon-map-runs-top-to-bottom-and-scrolls
---

# Generated dungeon map

## Status

Approved. Slice 1: settings, generator, checker and tools (this PRD). Slice 2: the run builds, saves and plays generated maps and
the hand-authored map and per-node leftovers are deleted. Slice 3: a balance pass with the route sim.

## Problem

Rooms are generated, but the map they sit in is one hand-placed scene (`data/dungeon/abyss_map.tscn`: 12 nodes, 7 levels). Every
run walks the same graph with the same perks in the same places, so the choices between doors are always the same choices.

## Requirements

- FR-1 The map is generated from the run's rng seed by a node-free `MapGenerator` (`features/dungeon/logic/`), so a run keeps one map
  (Continue rebuilds it) and a new run gets a new one. The map seed derives from the run seed and an attempt number with an explicit
  FNV-1a hash (`RoomSeed.for_map`).
- FR-2 The map is layered: level 1 is the hand-made edge of the abyss, the last level is the final room (a shop, a well and the boss),
  and every route has exactly `levels` stops (7). Levels in between hold 1 to 3 nodes (rows by level in the settings); the second level
  is as wide as the edge room has doors.
- FR-3 A room has one or two exit doors, so a node links forward to one or two nodes of the next level. Paths may split, and two paths
  may merge again; a split path may split again before a merge (three parallel paths). Links never cross.
- FR-4 Each middle node holds a fight room or a perk room (cauldron, campfire, altar, shop): a perk share by level, the kind chosen by
  weights among the kinds the rules still allow.
- FR-5 Rules every route obeys (each can be switched in the settings): a campfire within the last `campfire_window` levels before the
  final room; at most `max_shops_per_route` shops before the final room; the same perk never on two linked nodes (the final room's shop
  counts); two nodes of one level never share a perk kind.
- FR-6 `MapCheck` proves a map before it is played (layers, doors, every route's length and rules, the final room's well); a map that
  fails derives the next seed, up to `max_attempts`. `MapBuilder` returns the first that passes, or null (the run ends with an error,
  as for a room).
- FR-7 Every number and rule is in one file, `data/dungeon/map_generation_settings.tres` (`MapGenerationSettings`): the levels, the
  rows (width, perk share), split / merge / straight weights, the kind weights, the rules, the retries, the edge and final node
  templates, the combat and perk recipes and the reward pool.
- FR-8 The whole map is known from the first room (the overview map shows every node and link), as today. Node positions are laid
  out by the generator, one row per level from top to bottom, the nodes of a level spread across. Two to three levels show at a
  time and the map scrolls (ADR `the-dungeon-map-runs-top-to-bottom-and-scrolls`).
- FR-9 A saved run stores the settings fingerprint with the run seed; a changed fingerprint drops the run like a changed room library.
- FR-10 The hand-authored map scene, `DungeonLayout` and `MapMarker`, and the per-node encounter and well fields that no room reads
  (`guard_encounters`, `optional_encounters`, `well_spot`, the override path of `RoomWorld`) are removed: the hand-made rooms carry
  their own encounters.
- FR-11 A report tool prints what the settings produce over many seeds (`tools/rooms/map_report.gd`) and a screenshot tool photographs
  generated maps with the overview map (`tools/rooms/shoot_map.tscn`).

## Non-goals

- New node kinds (elite fights, mystery events); a map that reveals as it is walked; a run length other than 7 levels; generating the
  prologue's one-room map (it stays a one-node map built from its room).

## Success Metrics

- Two runs with different seeds walk different maps; one run rebuilds the identical map after Continue (FR-1).
- Every map a run plays passes `MapCheck`: each route has the same length and obeys the perk rules (FR-2, FR-5, FR-6).
- Retuning widths, perk shares, weights or rules needs no code change, only the settings file (FR-7).

## Open questions

- ~~Width and door count~~ Settled: up to three nodes per level, one or two doors per room.
- The perk share per level and the kind weights are starting values; the route sim decides them (slice 3).
