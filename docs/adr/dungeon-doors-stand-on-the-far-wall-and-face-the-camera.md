---
type: Architecture Decision Record
title: Dungeon doors stand on the far wall and face the camera
description: Every dungeon door stands on the far (north) wall of its room facing the camera; the six door rooms are entered from the south, west or east; SectionLint, RoomPlanCheck and the layout check reject any other door; the side and low gate drawings are gone.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-26T18:49:54Z
status: stable
lifecycle: accepted
deciders: []
---

# Dungeon doors stand on the far wall and face the camera

## Status

Accepted

## Context

The camera never turns: it always looks north. The starter sections had one pair of door rooms per wall, so a door could
stand on the left, right or near wall too, and the gate needed three views (front, side mirrored on the right, low), six
drawings in all, plus special cases for the map icon over it. A side gate is a thin strip, a near one shows its back:
both read worse than a gate seen from the front. The two hand-made rooms already had their doors on the far wall.

## Decision

- **Every dungeon door stands on the far (north) wall and faces the camera**, hand-made rooms included.
- **Six door rooms, three ways in.** `door_n_plain` / `_optional` are entered from the south (10 x 12 m, unchanged);
  `door_n_from_w_*` and `door_n_from_e_*` are new, entered from the west or east (12 x 12 m, so the fight in front of
  the door keeps its depth). The six rooms with the door on another wall are deleted. There is no door room entered from
  the north, since the door stands there: a path coming down the screen turns a corner first, with no generator change.
- **Three checks reject any other door**: `SectionLint` (faces the camera, and no floor of the section behind it),
  `RoomPlanCheck` (the same, with every joined section, so no room is played with a gate in front of another section's
  floor; about 1 door in 1000, rerolled) and `RoomLayoutCheck` (built rooms, the hand-made ones and the
  prologue's dead-end door too).
- **One gate view.** `GateSide` and the side and low drawings are deleted, with the mirroring and the icon special cases.
  `GateSet` holds `front_closed` and `front_open`. `GateView` still leans toward the camera like every standing drawing.
- `SectionLibrary.version` goes from 5 to 6. The saved shape is the same, so `SaveFile.SAVE_VERSION` stays: an
  expedition saved mid-run is dropped at launch by the resume validator and the rest of the save is kept.

## Consequences

- Two gate drawings are left to make instead of six.
- Every seed gives other rooms than before. Card, enemy and generation numbers are untouched.
- `tools/rooms/generation_report.gd` also prints how many layouts differ, which side the doors are entered from and how
  many doors do not face the camera (always 0).
- Extends [stitched rooms](room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe.md) and supersedes the
  three gate views of [dungeon scenery](dungeon-scenery-is-flat-pixel-drawings-on-the-3d-ground-with-the-walls-kept-as-invisible-collision.md).
- Rejected: only deleting the six rooms (rooms still build, but every door is then walked up to from below); turning the
  gate toward the camera while the door stays in a side wall (it would stand across its own opening).
