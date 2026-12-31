---
type: Architecture Decision Record
title: Cosmetic props dress stitched rooms from seeded slots after the plan check
description: Sections hold CosmeticSlot markers; after a room plan passes its checks, a node-free picker fills the slots with props from data/dungeon/props by the room seed; props only look, are not saved and never touch the plan
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T00:00:00Z
status: stable
lifecycle: accepted
deciders: []
---

# Cosmetic props dress stitched rooms from seeded slots after the plan check

## Status

Accepted. Extends `room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe` (PRD `stitched-room-interiors`).

## Context

Stitched rooms reuse 66 authored sections, so two rooms of the same sections look alike: only the enemies' encounters and
a few ingredients vary. The dungeon is a spirit dungeon and has no set dressing at all. Dressing must not cost the
guarantees of the generator: a room that passed `RoomPlanCheck` stays playable, a saved run rebuilds the same room, and
the tests stay deterministic.

## Decision

- **Slots, not props, in sections.** A section holds `CosmeticSlot` markers (`features/dungeon/world/cosmetic_slot.gd`):
  placement (floor or wall), the biggest prop size it takes (small, medium, large) and a fill chance. The assembler
  replaces each slot with the picked prop or removes it, so a built room holds no slot.
- **Props are data.** A `CosmeticProp` resource per prop (optional picture, width, height, size, placements, weight, depth range, cap per
  room) in `data/dungeon/props/`, listed in `prop_library.tres` (an explicit list, as for sections). A recipe points at
  the library through `RoomRecipe.props`; none means bare rooms. 14 props to start: spirit candles, paper lantern, stone
  lantern, offering bowl, jizo statue, fox statue, soul flames, charm stake, grave marker, bone pile, glow mushrooms, wind
  chime, spirit mirror, broken torii. Until there is art each prop is the shared placeholder: a white box with a border and the prop's name written on it (`PlaceholderBillboard`); setting `CosmeticProp.art` swaps in a picture.
- **After the check, from the seed.** `RoomPlanner` runs `CosmeticPicker` only once a plan has passed. The picker is
  node-free and a pure function of the room seed (its own FNV-1a stream, a fixed number of draws per slot so an empty slot
  does not shift the others), stored on `RoomPlan.cosmetics`. A prop repeats less often in a room (weight x 0.35 per use)
  and never beyond its cap.
- **Looks only.** A prop is a `PlaceholderBillboard` with no collision, no state and no save entry, so the walk grid, the
  checks, the route sim and saved rooms are untouched, and the library has no version: adding a prop only changes looks.
  Fights fade a prop that hides an actor like any billboard.
- **Slots stay clear.** `SectionLint` requires a slot to stand on the ground, outside walls, at least 2.5 m from a socket
  and 1.6 m from any spot, enemy, door, door front, spawn or feature, a wall-placed slot near a wall, and at most 8 per
  section. `tools/rooms/build_sections.py` places them (along the walls, in corners and, in big rooms, on the open floor).

**Amended** by [the dungeon look](the-dungeon-look-is-one-biome-resource-per-depth-drawn-as-flat-unlit-cut-outs.md): the props are the
biomes' own (no Japanese pieces any more), kept to their depths by `min_level` / `max_level`, each a `SceneryArt` with
infected versions. The slot nearest each used exit takes a lit prop (`lights_exits`) when one fits, whatever its chance. In a
fight every prop leaves completely. What needs collision is a
[walk-in find](walk-in-finds-stand-round-a-gathering-spot-and-are-left-out-where-they-do-not-fit.md); props keep clear of it.

**Amended** by [solid decorations](heavy-decorations-are-solid-at-the-foot-and-left-out-where-they-are-in-the-way.md): "Looks only" no longer
holds for the heavy props. They have a small box at the foot, and one that would be in the way is left out after the picks.

**Amended** 2026-12-31 by [biomes named on the prop](each-decoration-names-the-biomes-it-may-stand-in.md): `biomes` replaces
`min_level` / `max_level`, and two of the same prop keep a distance.

## Consequences

- Rooms of the same sections now look different; a designer adds a prop by saving a `CosmeticProp` and listing it.
- Props are small (up to 1.7 m) so the fixed top-down-ish camera is not blocked; the room photo tool
  (`shoot_room.tscn -- stitch ...`) writes close-ups of the first props for review.
- Rejected: placing props freely by the generator (needs collision rules and a path check); making props part of the plan
  check (couples looks to playability); saving the picks (they follow from the seed).
