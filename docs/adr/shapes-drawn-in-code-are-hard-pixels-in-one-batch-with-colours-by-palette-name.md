---
type: Architecture Decision Record
title: Shapes drawn in code are hard pixels in one batch with colours by palette name
description: UI shapes that change while playing (meters, clocks, star lines, the espresso cup) are drawn by PixelBatch on the same 4 pixel grid as the UI set, one draw call per control, and name their colours from the palette baked into the theme
tags: []
generated:
  by: arkouda/0.8.0
  at: 2027-01-02T03:21:53Z
status: stable
lifecycle: accepted
deciders: []
---

# Shapes drawn in code are hard pixels in one batch with colours by palette name

## Status

Accepted. Builds on `the-ui-is-one-pixel-art-set-baked-into-the-project-theme`.

## Context

The pixel-art UI set gives frames, buttons, bars and icons as drawings. Some parts of the UI change shape while playing: the heat and stir
meters, the patience clocks, the star map, the espresso cup and jug, latte art, the touch pads. They were drawn with smooth circles,
arcs and lines, each script with its own typed colours and often one draw call per shape.

## Decision

- `PixelBatch` (`core/ui/pixel_batch.gd`) turns rects, frames, discs, rings, pies, polygons and lines into squares of 4 screen pixels, the
  size of a drawn pixel of the set, and draws all of a control's shapes in one call.
- Colours are palette names. The bake writes the palette into the project theme (type `Palette`), so a script asks for
  `PixelBatch.colour("Green base")` and exports the name, not a `Color`. A palette change needs only a bake.
- A control redraws only when something moved by a whole pixel or a step.

## Consequences

- The spell book went from 393 to 297 WebGL draw calls and the full cafe from 289 to 276.
- Steps are visible in slow movements; that is the look.
- The cauldron, celebration effects (fireworks, confetti, glows, puffs) and the placeholders of people and furniture keep their own
  drawing until they get real art.
- Alternative not taken: an atlas frame for every state. Meters, clocks and latte art have too many.
