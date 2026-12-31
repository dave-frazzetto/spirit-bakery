---
type: Architecture Decision Record
title: Walk-in finds stand round a gathering spot with small collision and are left out where they do not fit
description: 'A stitched room may hold one walk-in find (gravestones, ruined church, small shrine, giant nest) round a gathering spot: picked from the room seed after the plan check, with small collision boxes, left out where it does not fit, never costing the seed.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-28T22:17:54Z
status: stable
lifecycle: accepted
deciders: []
---

# Walk-in finds stand round a gathering spot with small collision and are left out where they do not fit

## Status

Accepted. Amended 2026-12-31 by [biomes named on the find](each-decoration-names-the-biomes-it-may-stand-in.md): a find goes by
biome instead of depth, and weights that add up to less than 1 leave rooms without one.

## Context

The biomes ADR asks for places the witch can walk into: gravestones, a ruined church, a small shrine, a giant nest.
Cosmetic props are looks only and have no collision
(`cosmetic-props-dress-stitched-rooms-from-seeded-slots-after-the-plan-check`), so a find cannot be one. A resumed room
is rebuilt from one saved seed with a single try: anything that could make a seed fail would end the player's run.

## Decision

- A find is a `WalkInFind` scene (several `FindPiece` drawings at their own depth and a `Solid` body with small boxes),
  described by a `FindData` in `data/dungeon/finds`. It is neither a `WallBlock` nor a billboard.
- `FindPicker` (node-free, its own numbers from `<seed>:finds`) runs after `RoomPlanCheck` has passed: at most one find
  per room, round a kept gathering spot (never the well's, the entry's or one in a shopkeeper's chamber), checked again with its boxes. Where it does
  not fit, the next place and the next spot are tried, then the find is left out. The seed is never rejected.
- The gathering spot is not moved, renamed or reparented: its path is the save key and the yield seed.
- Nothing is saved. Rarity is the find's weight, how often a room tries at all is `FindLibrary.chance`.
- In a fight the find leaves with the other decorations and its boxes do not count for the formation; a witch left
  inside a box is moved out when the fight ends.
- The first approach to each kind plays one line of Obi's, once per save (`find_approached`, story only).

## Consequences

- A find can be designed in the editor and added as data; its footprint is read from its scene.
- Not every room that tries a find gets one. `tools/rooms/generation_report.gd` prints the fit rate per kind.
- The actors of a fight may stand where a faded find is.
- Resumed runs saved before this change can show a find, and lose a cosmetic prop under it.
