---
type: Architecture Decision Record
title: The witch is hand-drawn frames in five directions, three mirrored
description: The witch's walk and idle are hand-drawn pixel frames (24x32, 32 px per metre) in five Pixelorama projects, the source of truth, exported read-only into a SpriteFrames; the three left directions mirror the right ones and WorldWitch owns her facing.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-25T16:53:13Z
status: deprecated
lifecycle: superseded
superseded_by: the-witch-is-drawn-in-all-eight-directions-and-never-mirrored
deciders: []
---

# The witch is hand-drawn frames in five directions, three mirrored

## Status

Superseded by `the-witch-is-drawn-in-all-eight-directions-and-never-mirrored` (all eight directions are drawn; the facing rules stay).

## Context

The witch was a placeholder block. She walks a 2.5D room whose camera never yaws, and the owner draws pixel art in
Pixelorama and wants to retouch single frames by hand. Enemy frames are generated from one drawing (ADR
`enemy-animations-are-pixel-art-frames-built-from-one-drawing-into-spriteframes`); a character seen walking in every
direction cannot be made that way.

## Decision

- Source of truth: five Pixelorama projects in `assets/art/characters/witch/` (front, front_side, side, back_side,
  back; 24x32, 32 px = 1 m, feet on the bottom row, tags `idle` and `walk` of 4 frames each). The side ones face
  screen right.
- `tools/art/character_frames/build.sh witch` only reads them and writes `frames/` strips and
  `data/world/sprites/witch_frames.tres` (looping `idle_<direction>` / `walk_<direction>`), warning about colours
  outside the palette. No tool ever writes a project.
- Left, front-left and back-left are the right-facing frames mirrored (`PlaceholderBillboard.flip_h`).
- Facing rules are node-free (`Facing8`): world +x is screen right, +z is the front; the nearest of 8 directions,
  with a stickiness so an analog stick does not flicker; from a diagonal, one of its two halves turns her only after it
  was held a moment, so two keys let go a few frames apart keep the diagonal.
- `WorldWitch` owns the facing: walking she faces her movement, standing she keeps the last one, she starts facing
  front, and a staged fight turns her to the middle of the enemy group. Speeds and thresholds are in
  `data/world/witch_look.tres` (`WitchLook`). `PlaceholderBillboard` only gained a choosable idle loop, a flip and a
  playback speed. Obi keeps the placeholder and `facing_away`.

## Consequences

- Changing her art is a Pixelorama edit plus one build run; hand retouches are never overwritten.
- A mirrored frame also mirrors anything one-sided in the drawing (an item in a hand, a hair parting).
- She has no attack, hit or death frames: the fight movements (hop, shake, flash, fade) stay tweens.
- In the depth formation the enemies stand north and to one side of her, so the nearest direction is the
  three-quarter back view (`back_side`), not the straight back.
