---
type: Architecture Decision Record
title: Platform effects are hard-stepped pixel strips
description: 'Obi''s bolts and casts and a gathering spot''s particles are strips of square frames at 32 px per metre in palette colours: an effect changes frame to grow or fade, it is never scaled, blurred, additively blended or tinted; the soft dot stays with the 2D effects.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-27T09:46:43Z
status: stable
lifecycle: accepted
deciders: []
---

# Platform effects are hard-stepped pixel strips

## Status

Accepted

## Context

The platform of the dungeon becomes flat pixel art ([art rules](dungeon-art-on-the-platform-is-flat-unlit-pixel-sprites-in-the-3d-world.md),
Trello #130). Obi's bolts and the poof of a gathering spot (`GatherFx`) and his casts in a fight (`CastFx3D`) were smooth
gradients (`core/ui/juice/soft_dot.tres`, `CastSettings.ring_texture()`), added over the picture and scaled to any size, in
colours of no palette. The soft dot is shared with the card flights, the Combat Test and the Moonlight reveal, which are 2D
interface and keep it.

## Decision

- **An effect is a strip**: a PNG of square frames side by side, at 32 px per metre, in palette colours, nearest filtering,
  normal blending. `PixelStrip` (`core/world/pixel_strip.gd`) shows one on a sprite or plays it once in the life of a
  particle.
- **It changes frame, it is never scaled.** A bolt's burst, the growing ward ring, a particle that crumbles away: all are
  drawn frames. The ring takes the drawn frame nearest to the radius `CastSettings.ward_radius` asks for. A strip shows at
  its true size, so the old size and colour fields are gone.
- **Only glows are see-through** (Obi's tier glow, the halo of a bolt, the inside of the ward), in two or three flat
  steps; the glow and the ward come and go in thirds of their opacity. The ward lies on the floor behind whoever stands in
  front of it.
- **Colours**: the bush's bolt is Witch purple; the tree's bolt and the ward are Obi blue; the glows by tier are Witch
  white, Moonlight yellow, its darker shades, Link pink; flames are Moonlight yellow, never red (danger); fireworks pick
  one of four ramps.
- **No tint**: leaves are always green and chips always wood. They no longer lean toward the ingredient's colour, which
  made colours outside the palette; the icons flying to the bag say what was found.
- The strips are set in `data/combat/cast_settings.tres` and `data/dungeon/gather_fx_settings.tres`. Today's are stand-ins
  drawn by `tools/art/build_effect_strips.gd` into `assets/art/dungeon/placeholder/effects/`; `tools/art/dungeon_art_report.gd`
  lists them.
- Timing, particle counts, speeds and sounds do not change.

## Consequences

- The bloom and the tone mapping of the room still change the colours on screen a little (lights and post-processing are
  exempt until a later pass).
- `CastFx2D` (the Combat Test) keeps the soft look and the `tier_colors`, `tier_glow_sizes` and `ward_color` fields, which now
  serve only it.
- The dust of a landing (`DustPuff`) and the card flights are not part of this and stay as they were.
- Screenshots: `tools/rooms/platform_fx_probe.gd` (a `tools/web_shots` probe).
