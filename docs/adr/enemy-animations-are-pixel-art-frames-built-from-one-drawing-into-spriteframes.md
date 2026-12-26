---
type: Architecture Decision Record
title: Enemy animations are pixel art frames built from one drawing into SpriteFrames
description: An enemy's idle, attack, hit and death are flipbook frames generated from its one Pixelorama drawing by tools/art/enemy_frames (eye overlays, nearest-sampled bends), saved as strips plus a SpriteFrames in data/enemies/sprites that PlaceholderBillboard plays on an AnimatedSprite3D.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T16:57:00Z
status: deprecated
lifecycle: superseded
superseded_by: enemies-are-hand-drawn-frames-with-one-tag-per-animation
deciders: []
---

# Enemy animations are pixel art frames built from one drawing into SpriteFrames

## Status

Superseded by `enemies-are-hand-drawn-frames-with-one-tag-per-animation`.

## Context

The owner draws enemies as pixel art in Pixelorama (64x80, 80 px per metre) and does not animate. Fights need an idle,
an attack, a hit and a death per enemy. Bending the whole sprite in code (scale, shear) would be smooth but breaks the
pixel grid, and nothing it produces can be retouched by hand.

## Decision

- An enemy's animations are flipbook frames built from its one drawing by `tools/art/enemy_frames/build.sh <id>`:
  the drawing (`assets/art/enemies/<id>/<id>.pxo`) plus eye overlays (`parts/*.png`, made once from the drawing by
  colour and kept so they can be redrawn) is bent per frame with nearest sampling, so every frame keeps the drawing's
  own colours and grid. The motion of each animation is a table in the build script.
- Output: one strip per animation (`frames/idle.png`, `attack.png`, `hit.png`, `death.png`, the canvas plus 8 rows
  of headroom), every frame in one tagged Pixelorama project (`frames/<id>_frames.pxo`) to look at or retouch, the
  still `<id>.png`, and the `SpriteFrames` the game plays (`data/enemies/sprites/<id>_frames.tres`). Strips are
  imported lossless with no VRAM compression in 3D.
- `EnemyData.sprite_frames` holds it; `EnemyData.sprite` stays the still for the 2D views. `PlaceholderBillboard`
  draws an `AnimatedSprite3D` (nearest filter) when it has `sprite_frames`: idle loops from a random frame, the lunge
  plays attack, the hit plays hit, death plays death and then fades. Animations play at their own speed, not squeezed
  into the fight beat. Enemies with art show no name label, like props.

## Consequences

- A new enemy with frames is a drawing plus one build run; a different body shape may need its own motion table.
- Rebuilding overwrites the strips and the tagged project: hand retouches go into the drawing or the eye overlays, or
  the strips are edited by hand and the build is not run again.
- Code that walks sprites (the fight fader, the occlusion candidates) works on `SpriteBase3D`, not `Sprite3D`.
