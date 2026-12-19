---
type: Architecture Decision Record
title: Generation parameters live in one settings file by room scenario and progression
description: Every number of the room generator (fights, gathering spots, wells, shape, cosmetic density, checks, attempts) is in data/dungeon/generation_settings.tres, a table of rows by room kind and map level; recipes only point at it.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T00:00:00Z
status: stable
lifecycle: accepted
deciders: []
---

# Generation parameters live in one settings file by room scenario and progression

## Status

Accepted. Extends `room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe` (PRD `stitched-room-interiors`).

## Context

The generator's numbers sat on the `RoomRecipe` resources (two of them, combat and perk): fights as a linear formula
(`fights_base`, `fights_per_level`, min, max), spots and wells as fixed caps and chances. A designer could not say "a
campfire room at level 4 has 6 fights, 3 to 4 gathering spots and a well half of the time" without editing code, nor
shape the numbers by how deep the player is, and the values were spread over two files.

## Decision

`GenerationSettings` (`data/dungeon/generation_settings.tres`) is the one place:

- `scenarios`: one `RoomScenario` per room kind (combat, cauldron, campfire, altar, shop), each a table of `RoomStage`
  rows by map level (progression). A row applies from its `from_level` until the next row starts. A kind with no scenario
  uses the combat one.
- A `RoomStage` row holds fights (a min / max range: all guards count as one, the rest are optional enemies), the gathering
  spots kept besides the always-kept ones (a range), the well chance (at most one well per room), cosmetic density, and the
  shape of the room (door and feature connectors, extra dead-end legs, hub, blocker and exit blocker chances).
- The settings themselves hold what does not change with depth: the checks every room must pass (feature depth, the
  first-view box, fight clearance) and how often the generator retries.
- `RoomRecipe` keeps its identity (section library, encounter ramp, cosmetic props) and points at the settings. Both recipes
  share the one file. `RoomRecipe.fingerprint` includes the settings, so retuning a value drops a saved run instead of
  rebuilding rooms its saved spots no longer match.
- The starting table reproduces the numbers of the old recipes (3, 4, 5, 6, 7 fights by level 1 to 5), so balance is
  unchanged. `tools/rooms/generation_report.gd` prints what a table produces over many seeds.

## Consequences

- Tuning is data only: add a row to give deeper rooms their own numbers, add a scenario to give a kind its own table.
- More than one well per room is not supported (it needs per-well ids in the room and the save); the chance is a 0 or 1.
- The room's scenario is the node's kind, so a map node that changes kind changes its table.
