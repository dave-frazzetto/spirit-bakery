---
type: Architecture Decision Record
title: Dungeon maps are generated from the run seed
description: The dungeon map is built by a node-free generator from the run's seed and one settings file, checked route by route, and rebuilt on Continue from the same seed; the hand-authored map scene and the per-node room overrides are removed
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T21:32:11Z
status: stable
lifecycle: accepted
deciders: []
---

# Dungeon maps are generated from the run seed

## Status

Accepted. Follows `room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe` (PRD `generated-dungeon-map`).
Supersedes `dungeon-maps-as-layout-scenes` for the dungeon (the prologue's one-room map is built in code).

## Context

Room interiors were generated, the map between them was a hand-authored scene: the same 12 nodes every run. The map is a small
graph with a few hard rules (the same length on every route, perk placement), which suits a seeded generator better than
hand placement. The generator already existed for rooms, so its shape (seed, settings file, node-free generator, a checker that
proves the result, rerolls on failure) is reused.

## Decision

- `MapGenerator` (node-free) builds a layered graph: the widths per level, then the links of each pair of neighbouring levels as a
  random non-crossing staircase (a node has one or two doors; a split, a merge and a straight step are weighted choices, a small
  memoised search keeps every step finishable), then the kinds: a campfire is placed first where every route meets one before the
  final room, the rest roll combat or a perk under the rules.
- `MapCheck` proves the result on every route; `MapBuilder` tries seeds `RoomSeed.for_map(run_seed, attempt)` until one passes.
- All numbers and rules, and the templates of the two hand-made ends (the edge room, the final room), live in
  `data/dungeon/map_generation_settings.tres`.
- The seed comes from the run's rng seed, so a save needs only the run seed and the settings fingerprint to rebuild the map.
- The hand-authored map scene (`abyss_map.tscn`) is deleted, and with it `DungeonLayout` and `MapMarker`. The per-node encounter
  and well fields no room reads, and the override path of `RoomWorld`, are removed: the edge and the prologue rooms carry their own
  encounters, the stitched rooms take theirs from the encounter ramp.

## Consequences

- A run's route choices differ from run to run; balance is measured over many map seeds by the route sim, not on one map.
- Tests and sims build maps from seeds; a test that needs a node finds it by kind or level, never by a fixed id.
- Changing a rule or a number in the settings drops a saved run once (the fingerprint), like a change of the room library.
- A new node kind later is one more weight in the settings and a room recipe.
