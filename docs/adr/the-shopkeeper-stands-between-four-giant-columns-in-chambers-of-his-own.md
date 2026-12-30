---
type: Architecture Decision Record
title: The shopkeeper stands between four giant columns in chambers of his own
description: The shopkeeper always stands in the centre of a square of four giant columns, in four feature chambers of his own (tag shop) that the generator gives to every shop room, the final one too, and to no other; the four are never broken off
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-30T14:13:36Z
status: stable
lifecycle: accepted
deciders: []
---

# The shopkeeper stands between four giant columns in chambers of his own

## Status

Accepted. Adds to `room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe`; the columns are those of
`the-dungeon-look-is-one-biome-resource-per-depth-drawn-as-flat-unlit-cut-outs`.

## Context

The owner wants the chained shopkeeper always to stand in the centre of a square of four giant columns of the biome: dead
trunks, rock pillars or giant roots. He stood at the far wall of the feature chamber that campfires, cauldrons and altars
use too, so there was no room round him and no way to promise columns for him alone.

## Decision

- **Four chambers of his own,** `shop_n`, `shop_e`, `shop_s` and `shop_w`, one per way in, as large as the
  `feature_*` ones (12x14 and 14x12), so a room with a shop fits together as often as before.
- **The square is authored, not spawned.** The `FeatureSpot` is the middle of four ordinary 1.5 m `WallBlock`s, 2.6 m
  from him both ways. Any block that size is already drawn as a giant column of the biome, solid, and see-through when it hides
  something.
- **The tag `shop`** makes a feature section one of his. `RoomGenerator` offers them to SHOP rooms and to nothing else, and
  offers a SHOP room no other feature chamber; the final room's shop goes the same way. `SectionLint` checks the square,
  `RoomPlanCheck` the match of room and chamber.
- **Never a stump.** `InnerWallSet.short_share` skips the columns round him (`InnerWallPlan.stays_tall`).
- **No walk-in find in his chamber** (`FindPicker.candidate_spots`): it stood against a column and in the way round.
- The library's version goes up, so a run saved before is dropped, as with every change of the sections.

## Consequences

- About 3.7 m between two columns and 2.1 m between a column and the wall: the witch can walk between them and all round.
- Over 1750 rooms the first seed passed as often as before (1385 against 1382) and none failed.
- Fewer shop rooms have a walk-in find (level 3: 67 of 255 rooms instead of 97; level 6: 56 of 188 instead of 94).
- Standing close behind him the witch is hidden: only walls and columns turn see-through, he does not. That was so before, but
  the way round him invites it more.
- A new shop chamber is a scene with the tag; the linter says what it lacks. There must stay one for each way in.
- `build_sections.py --only shop_` writes these scenes and leaves every other, and the library, alone.
- Rejected: columns spawned in code round him (the linter, the reachability check and the prop check would not know them), 2 m
  blocks (they take the wide drawings and narrow the way), and the square in every feature chamber (it is his mark).
