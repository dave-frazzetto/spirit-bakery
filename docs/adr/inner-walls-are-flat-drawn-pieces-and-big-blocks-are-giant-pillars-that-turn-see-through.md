---
type: Architecture Decision Record
title: Inner walls are flat drawn pieces and big blocks are giant pillars that turn see-through
description: Walls inside a dungeon room are unlit pixel pieces (top, front, two sides) over the undrawn collision boxes; big blocks become giant pillars whose shaft rises past the view and fades while it hides the witch, a fighter or a near thing; the foot stays solid.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-27T09:54:19Z
status: deprecated
lifecycle: superseded
superseded_by: the-dungeon-look-is-one-biome-resource-per-depth-drawn-as-flat-unlit-cut-outs
deciders: []
---

# Inner walls are flat drawn pieces and big blocks are giant pillars that turn see-through

## Status

Superseded by [the dungeon look](the-dungeon-look-is-one-biome-resource-per-depth-drawn-as-flat-unlit-cut-outs.md): walls and columns are now
cut-outs per biome; the see-through rule stays and covers low walls and the whole column.

## Context

The first pass of full pixel art in the dungeon (Trello #130) covers what stands on the platform. The walls inside a room
(floor on every side) were the only solid 3D shapes left there: about 5 pillars (1.5 x 1.5 m, some 2 x 2 m) and 19 pieces of
wall per stitched room, mostly 3.5 x 0.5 m and 0.5 x 3.5 m runs between two joined sections, often back to back. The
owner wants flat drawings, and the big pillars to become giants that rise out of sight. The game stays 2.5D: the camera, the
depth, the collision boxes, the background and all lights stay.

## Decision

- **Flat pieces over the undrawn boxes.** `InnerWalls` lays unlit quads on each wall: a top, a front, and the left and right
  faces (the camera has no yaw, but its perspective shows them; the far face is never drawn). The `WallBlock`s are not drawn and
  stay the collision, unchanged. `core/world` is not touched, so the bakery and the cafe look as before.
- **Squares of 0.5 m.** Every section wall is a whole number of them, so the node-free `InnerWallPlan` lays walls out in
  squares and each square picks its piece by its neighbours: ends, inside and outside corners, a repeating middle, no seam
  between walls that touch. A drawing is 64 pixels wide: left end 16, middle 32, right end 16.
- **Giant pillars.** A block at least `pillar_min_side` wide and deep keeps its footprint as a foot; a shaft 0.25 m inside
  it repeats its drawing up to `shaft_height`, past the top of every view, darkening in hard steps. `short_share` (0 by
  default) breaks a share of the pillars off low, for rooms that feel crowded.
- **See-through.** A shaft fades to `alpha` while it hides the witch, any fighter of a running fight (every formation),
  or, near the witch, an enemy, a gathering spot, a feature or a door; also when the camera is right beside it. It returns
  after `hold_seconds` of hiding nothing. The foot stays solid. `SeeThroughRule` (node-free) decides with
  `FightOcclusion`, `PillarSight` fades with a `FightFader` of its own, so a fight's fader never fights over a shaft. The check
  runs every `check_seconds` in every state from what is on screen, so nothing must be undone when a fight ends or is
  broken off; leaving the room restores at once. Tunables: `data/dungeon/see_through_settings.tres`.
- **Low walls fade like any prop** in a depth fight; walls that touch fade together.
- **Few draw calls.** All drawings go on one sheet built at load, one plain unshaded material (so `FightFader` needs no
  stand-in): one mesh per group of touching walls, one for all feet, one per shaft. A room costs as many draw calls as before.
- **Stand-ins.** The eleven drawings (`data/dungeon/scenery/inner_wall_set.tres`) are built by
  `tools/art/build_inner_walls.gd` and listed by the art report.

## Consequences

- The owner replaces a piece by saving a PNG and setting its `texture`, with no code. A new section wall should be a multiple
  of 0.5 m, on the 0.5 m grid (a pillar may stand anywhere).
- Inner walls no longer darken with the room's light: they show their own colours. No inner wall stands in the prologue.
- `EdgeFogSettings.inner_wall_color` is gone. `WallBlock.stone` stays in `core/world` but no dungeon room uses it.
- Rejected: one upright drawing per footprint (a run along the view would be seen from its thin end, and the floor behind
  a flat pillar would look walkable); fading shafts with the fight's own fader (its restore at the start of every fight
  would make them flash solid).
