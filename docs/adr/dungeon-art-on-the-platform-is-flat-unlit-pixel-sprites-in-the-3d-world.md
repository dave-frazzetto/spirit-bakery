---
type: Architecture Decision Record
title: Dungeon art on the platform is flat unlit pixel sprites in the 3D world
description: 'The art rules of the 2.5D dungeon: flat unlit pixel sprites on the platform, light painted from the top left, no mirroring once each side is drawn, glows are sprites, characters never tinted, doors face the camera; background, cliff, fog, mist, specks and all lights are exempt until a later pass.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-26T18:49:54Z
status: stable
lifecycle: accepted
deciders: []
---

# Dungeon art on the platform is flat unlit pixel sprites in the 3D world

## Status

Accepted

## Context

The dungeon moves to full pixel art (Trello #130). The game stays 2.5D: a 3D world, a perspective follow camera, flat
drawings standing on a 3D ground. The art is made in several passes and by several hands, so the rules must be written
down once. The first pass covers the platform only: what the witch walks on and what stands on it.

## Decision

The rules for art on the platform (floor, walls, gates, props, gathering spots, centrepieces, characters):

1. **Flat, unlit pixel sprites placed in the 3D world.** A drawing shows its own colours, the room's lights do not
   change it. "Flat" is about the drawing: the 3D placement, the lean toward the camera, billboards, invisible walls and
   collision bodies stay. Never a 2D scene, a TileMap or a 2D camera.
2. **Light is painted in, from the top left**, the same in every drawing.
3. **No mirroring once each side is drawn.** A drawing may stand in mirrored for a side that has none yet; once
   that side is drawn the game shows the drawing as it is. The witch has all eight directions drawn
   ([ADR](the-witch-is-drawn-in-all-eight-directions-and-never-mirrored.md)).
4. **Glows are sprites**: a glow is drawn, not made by a light or an emission (how: [ADR](glows-are-stepped-additive-sprites-that-skip-shielded-drawings.md)).
5. **A character is never tinted to fit a room.** She looks the same in every room.
6. **Doors face the camera**, on the far wall ([ADR](dungeon-doors-stand-on-the-far-wall-and-face-the-camera.md)).

32 pixels per metre, nearest filtering, no rescaling and the one palette hold as before
([dungeon scenery](dungeon-scenery-is-flat-pixel-drawings-on-the-3d-ground-with-the-walls-kept-as-invisible-collision.md)).

**Exempt until a later pass:** the abyss background, the cliff under the floor, the edge fog, the fight mist, the drifting
specks and all lights. They keep their shaders, meshes and lights, and work on the platform leaves them alone.

## Consequences

- New platform art follows the rules from now on. What is older is brought over by the next slices of #130: the gate and
  floor shaders are still lit by the room, and some props still carry a light. The inner walls are
  [done](inner-walls-are-flat-drawn-pieces-and-big-blocks-are-giant-pillars-that-turn-see-through.md).
- Rule 6 is enforced by code (lint, plan check, layout check). The others are checked by looking at screenshots; the palette
  by `tools/art/dungeon_art_report.gd`.
- Supersedes "standing scenery is lit" and the mirrored side gate of the dungeon scenery ADR.
