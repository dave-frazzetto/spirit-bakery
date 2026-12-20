---
type: Architecture Decision Record
title: Phones draw at two pixels per point without the dungeon glow
description: On phones and tablets the page caps devicePixelRatio at 2, the dungeon's glow is off and the bakery's cauldron is redrawn 15 times a second; ?perf=1 shows a speed readout to measure on a real device
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T13:51:59Z
status: stable
lifecycle: accepted
deciders: []
---

# Phones draw at two pixels per point without the dungeon glow

## Status

Accepted

## Context

The web build lagged on an iPhone 13. Its screen has 3 pixels per point and Godot draws every one (2532x1170); touch mode
already drew the 3D at 75%, but not the UI. Switching parts off one at a time (headless Chrome on a Mac at that size,
about 12 ms a frame exploring, +-1 ms of noise) showed the stone floor (2.5 ms), the resolution (1.5 ms), the glow (1.3 ms)
and the bakery's cauldron (3.5 ms, measured once) as the costs; the doors' small viewports, the fog and the vignette made
no clear difference. A Mac cannot tell the frame rate of the phone.

## Decision

- `web/head_include.html` caps `devicePixelRatio` at 2 (`MAX_PIXEL_RATIO`) where the pointer is a finger. Godot has no setting
  for it (`allow_hidpi` off would mean 1, too soft to read).
- `TouchSettings` gains `world_glow` (off: the dungeon's `Environment` glow) and `cauldron_fps` (15: `WorldCauldron` steps its
  art and its viewport itself). Touch mode only: the mouse and keyboard game looks as before.
- `stone_ground.gdshader` works out the moss only where there is some, and skips the finest grain: the same look everywhere.
- `PerfOverlay` (autoload, `core/debug/`) shows frame time, scripts, drawing, draw calls and resolution with `?perf=1` or
  `-- --perf`; without it, it removes itself at launch.

Rejected for now: fewer lamp lights (they carry the mood, about 1 ms), baking the floor into a texture (next step if the
readout shows the phone's GPU is still the limit), threads (GitHub Pages cannot send the headers they need).

## Consequences

- Text and edges are slightly softer on phones.
- With nearly everything hidden a frame still took about 9 of 12 ms on the Mac: if "scripts" or "draw" are high on the
  phone, the next fix is there and not in the picture.
