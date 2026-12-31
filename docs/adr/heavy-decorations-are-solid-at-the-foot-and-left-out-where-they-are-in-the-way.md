---
type: Architecture Decision Record
title: Heavy decorations are solid at the foot and left out where they are in the way
description: Props that look heavy get a small collision box at their foot, from CosmeticProp data; a node-free check leaves out a solid prop that would block or badly narrow a way, never costing the seed; fights ignore the boxes; only tall props hide the witch from enemies
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-29T17:13:51Z
status: stable
lifecycle: accepted
deciders: []
---

# Heavy decorations are solid at the foot and left out where they are in the way

## Status

Accepted. Amends `cosmetic-props-dress-stitched-rooms-from-seeded-slots-after-the-plan-check` (its "Looks only").

## Context

The owner wants the dungeon's decorations to have a place in the world: walking through a gravestone looks wrong. Until now
a cosmetic prop had no collision, so that dressing a room could not make it unplayable. That guarantee must stay: a
resumed room is rebuilt from one seed with a single try.

## Decision

- **Which.** Solid, for the witch and the enemies: gravestones, grave post, lantern, idol, small shrine, bone pile,
  offering bowl, candles. Walk through: mushrooms, soul flames, hanging bones, grass and other clusters. It is data:
  `CosmeticProp.foot` (width and depth in metres, 0 = walk through), `foot_offset`, `blocks_sight`.
  Since 2026-12-31 also solid: fallen log, dead trees, rocks, rope and pickaxe, bedroll, snail shell, sundial; walk through:
  white flowers, dead birds.
- **Small.** The box covers what touches the ground, so nobody snags on the drawing (`SolidFoot`, under the billboard).
- **Sight.** Only a prop with `blocks_sight` (about a metre and taller: lantern, grave post, idol, shrine) reaches the line
  enemies look along; a low one stops their feet only.
- **Left out where it is in the way.** `SolidPropCheck` (node-free, after `CosmeticPicker`) drops a solid prop that is too
  near a gate, an enemy's body, a spot, the well, the centrepiece, the pentagram, the spawn or the find (distances in
  `CosmeticPropLibrary`; it is first moved aside by up to half a metre), or that cuts off more than a square metre of ground on the `WalkGrid` the plan check uses. The
  seed is never rejected and the other props keep their places.
- **Fights ignore the boxes,** like a walk-in find's: the prop is gone for the fight, formations are what they were without
  it, and whoever stands in a box when the fight ends is moved to the nearest free ground (`FootPush`).
- **Hand-placed props** of the abyss edge and the prologue carry the same node; their rocks and dead trees are solid too.
  In a section they are never left out by themselves: `SectionLint` reports solid ones (`SectionInfo.solids`) that leave no way of 2 m or
  stand within 1 m of the boss or the pentagram, and a test keeps the places of the boss fight free.

## Consequences

- A new prop says in its resource whether it is solid. In the survey made for this change fewer than one solid prop in a
  hundred was left out.
- A room load costs two more walk grids, and more in the rare room where a prop closes a way.
- Enemies slide along a prop or stop at it, as at a wall; they do not walk round it. A guard blocked on the way home goes back along
  its own way out (`EnemyPatrol`), since only arriving lets it notice her again. Obi has no collision and cannot get stuck.
- Nothing new is saved. A resumed run can lose a decoration that is now in the way.
- Rejected: a full-size box (she would snag and low props would hide her), and trusting the slot distances alone (a wide
  enemy or two wide props side by side are not covered by them).
