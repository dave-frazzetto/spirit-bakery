---
type: Architecture Decision Record
title: The crystal ball is drawn by a shader in whole pixels at every size
description: One shader draws the crystal ball, its rim, the cushion and the night at whatever radius it has now, a second the mist in front of the cards; both snap to drawn pixels of 4 screen pixels and take their colours from a strip baked out of the palette, and card backs have a drawing of their own for each distance, so nothing is ever stretched
tags: []
generated:
  by: arkouda/0.8.0
  at: 2027-01-02T02:58:05Z
status: stable
lifecycle: accepted
deciders: []
---

# The crystal ball is drawn by a shader in whole pixels at every size

## Status

Accepted. Builds on `level-up-offer-revealed-on-the-picker-s-own-cards` and `the-ui-is-one-pixel-art-set-baked-into-the-project-theme`.

## Context

The level-up moves into a crystal ball that grows from 640 to 2100 pixels (Trello #200: the same reveal, in pixel art). A drawing
that is enlarged on the way has pixels of every size, and one drawing per size would be dozens of large textures. The old ball was
seven soft layers over much of the screen.

## Decision

- `crystal_ball.gdshader` draws everything behind the cards on one opaque full-screen quad: night, rim, highlight, thin mist, stars,
  cushion. `crystal_mist.gdshader` draws the mist in front of them, on a quad no larger than the ball and only while there is mist.
  Both share `crystal_ball.gdshaderinc` and work on the centre of each drawn pixel (4 screen pixels). `LevelReveal` only gives them
  the radius, the centre and the drift, in whole drawn pixels.
- The colours are a strip baked from the palette by name (`tools/art/build_reveal_art.gd`), never typed in the shader.
- The mist is a still noise cut into hard steps. It moves 8 times a second by one drawn pixel.
- Card backs have seven drawn sizes; the table stands at the nearest one (`CardBack.drawn_scale`). Turning over drops columns.
- The flying rare card's 3D view is drawn at a quarter of the size and enlarged without smoothing.
- Glow, ring and flash go in hard steps too. Text and card faces keep their own look.

## Consequences

- The ball has no PNG to retouch: its shape is changed in the shader include, its colours in the builder.
- Fewer layers: the level-up got a little faster (`docs/performance/README.md`).
- The cards come closer in seven visible steps while the ball grows by single pixels.
