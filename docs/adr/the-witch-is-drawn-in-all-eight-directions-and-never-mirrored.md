---
type: Architecture Decision Record
title: The witch is drawn in all eight directions and never mirrored
description: The witch has her own hand-drawn frames for all eight directions (eight Pixelorama projects, exported read-only), so her light always comes from the top left; the game never mirrors a character and PlaceholderBillboard has no flip.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-27T14:04:42Z
status: stable
lifecycle: accepted
deciders: []
---

# The witch is drawn in all eight directions and never mirrored

## Status

Accepted. Supersedes
[the-witch-is-hand-drawn-frames-in-five-directions-three-mirrored](the-witch-is-hand-drawn-frames-in-five-directions-three-mirrored.md);
everything of it that is not about mirroring is restated here.

## Context

Five directions were drawn and the game mirrored the three right-facing ones for left, front-left and back-left. Every
drawing has its light painted in from the top left, so a mirrored witch was lit from the top right: her light jumped
sides when she turned. The art rules allow mirroring only until each side is drawn (ADR
[dungeon-art-on-the-platform-is-flat-unlit-pixel-sprites-in-the-3d-world](dungeon-art-on-the-platform-is-flat-unlit-pixel-sprites-in-the-3d-world.md)).

## Decision

- Source of truth: eight Pixelorama projects in `assets/art/characters/witch/` (`witch_main` is the front; front_side,
  side, back_side face screen right; `witch_front_side_left`, `witch_side_left`, `witch_back_side_left` face screen left;
  back). 24x32, 32 px = 1 m, feet on the bottom row, tags `idle` and `walk` of 4 frames each.
- The left frames began as flipped copies of the right ones. The outline is the flipped one (but the brim's underside,
  which keeps the front view's), so both sides move alike; light and shadow were painted again from the top left, and the
  hat pleats, buckle, apron, bow and near arm sit on the side they belong to.
- `tools/art/character_frames/build.sh witch` only reads the projects. It writes the `frames/` strips and
  `data/world/sprites/witch_frames.tres` (looping `idle_<direction>` / `walk_<direction>`, the left ones ending in
  `_left`), keeps the uids of the file and its textures, and warns about colours outside the palette. No tool ever
  writes over a project.
- The game never mirrors her: `Facing8.DRAWN` names one drawing per direction, and `Facing8.is_mirrored` and
  `PlaceholderBillboard.flip_h` are gone.
- Facing is unchanged. `Facing8` is node-free: world +x is screen right, +z the front; the nearest of 8 directions with a
  stickiness; from a diagonal, one of its halves turns her only after it was held a moment. `WorldWitch` owns the facing:
  walking she faces her movement, standing she keeps the last one, she starts facing front, and a staged fight turns her
  to the middle of the enemy group. Speeds and thresholds are in `data/world/witch_look.tres` (`WitchLook`).

## Consequences

- Her light stays on the same side in every direction, in the dungeon, the fights, the bakery and the cafe.
- A one-sided detail (an item in a hand, a pin) can be added now, on its true side.
- A change to a right-facing frame must be drawn again in its left twin: nothing copies it over.
- She still has no attack, hit or death frames: the fight movements (hop, shake, flash, fade) stay tweens.
- Obi's Defense spin still turns him through a mirrored block; that is a movement and waits for his own art.
