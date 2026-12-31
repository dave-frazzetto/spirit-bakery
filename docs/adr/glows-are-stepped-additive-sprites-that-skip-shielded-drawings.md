---
type: Architecture Decision Record
title: Glows are stepped additive sprites that skip shielded drawings
description: 'Dungeon glows are GlowSprites: a camera-facing halo and an optional floor pool, stepped pixel strips at 32 px per metre drawn additively; characters and lamps are shielded through the stencil buffer so no glow tints them; a colour table says what glows; every lamp has a floor pool, the gate has none.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-27T08:20:07Z
status: stable
lifecycle: accepted
deciders: []
---

# Glows are stepped additive sprites that skip shielded drawings

## Status

Accepted. Amended by [the dungeon look](the-dungeon-look-is-one-biome-resource-per-depth-drawn-as-flat-unlit-cut-outs.md):
the floor is unlit, so every lamp has its pool.

Amended 2026-12-30 (owner, Trello #175): only decorations that are a real flame or lamp glow. See "What glows".

## Context

The dungeon's platform becomes flat, unlit pixel art
([ADR](dungeon-art-on-the-platform-is-flat-unlit-pixel-sprites-in-the-3d-world.md), Trello #130), so a lamp can no longer
show itself by lighting the floor: a glow is a sprite. The real lights stay for now, because the cave rock behind the
platform needs them, and `RoomWorld` shows only the first six of a room. Phones have no bloom. No glow may tint the witch,
yet an additive sprite brightens everything it is drawn over, her included when she walks behind a lamp.

## Decision

One piece, `GlowSprite` (`core/world`), with its look in a `GlowLook` resource (`data/dungeon/scenery/glows/`):

- **Halo and pool.** The halo faces the camera and brightens what is behind it; the pool lies on the floor. Both are strips
  of frames from small to large, two or three hard see-through steps of one palette ramp, 32 px per metre and never
  rescaled: size and colour are the drawing's. `FLICKER` jumps between the frames, `PULSE` breathes through them.
- **Plain material.** Unshaded, additive, no fog, no depth write, so `FightFader` fades a glow with its thing. A halo is no
  obstacle for the fight's occlusion test.
- **Not cut by the floor.** The halo slides towards the camera, shrinking to match, until its lowest row clears the ground.
  On screen nothing moves.
- **Shields.** `PlaceholderBillboard.glow_proof` lays an invisible overlay over a sprite that marks its pixels in the stencil
  buffer, and glows skip marked pixels. Characters, lamps and centrepieces are shielded; `scenery.gdshader` marks the gates
  itself. Off by default: the bakery and the cafe draw as before.
- **What glows.**

  | Colour | Things |
  | --- | --- |
  | Moonlight yellow | lanterns, candles, open gates, the campfire, the pentagram while it says "Go home" (before the boss is summoned, and once he is beaten) |
  | Obi blue | soul flames |
  | Green | the dungeon cauldron |
  | red | nothing on the platform; the pentagram in the boss's fight is drawn dark red without a glow |

  **A decoration glows only when it is a real flame or lamp:** lanterns, candles, soul flames. Anything else that glows looks
  as if the witch could use it. So the glow mushrooms lost their halo, pool and light (2026-12-30); their drawing stays, and
  since 2026-12-31 they are called plain `mushrooms`.

  A spent campfire or cauldron goes out. Every lamp glows, also past the cap on lights.
- **Pools.** The floor is unlit, so no lamp lights it twice: `GlowLook.show_pool` is on for every lamp, the campfire, the
  cauldron and the pentagram. The gate has no pool.
- **In fights** a glow leaves with its decoration; those of the gates and the pentagram stay.

## Alternatives

- *A shader that draws the rings*: any size without a drawing, but nothing for an artist to redraw, and the fader needs a
  plain material.
- *Drawing the halo behind its lamp by depth alone*: the tilted halo sinks into the floor and still covers a witch standing
  behind the lamp.

## Consequences

- The lamps' `light_*` values and lights are unchanged; they serve only the cave rock.
- The current strips are stand-ins from `tools/art/build_glows.gd`. A new glowing thing is a `GlowLook` and a `GlowSprite`.
- A shielded sprite costs one more draw call. A new character in the dungeon sets `glow_proof`.
- Glow and shield shaders are part of `RoomWorld.warm_up_effects`.
