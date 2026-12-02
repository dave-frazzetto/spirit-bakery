---
type: Architecture Decision Record
title: Compatibility renderer runs on ANGLE (Metal) on macOS
description: 'On macOS the Compatibility renderer uses the ANGLE driver over Metal instead of Apple''s native OpenGL: locked vsync, no shader-compile hitches; web and other desktops unchanged.'
tags: [rendering, performance, macos]
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T15:17:28Z
status: stable
lifecycle: accepted
deciders: []
---

# Compatibility renderer runs on ANGLE (Metal) on macOS

## Status

Accepted

## Context

The owner felt lag while exploring the dungeon on an Intel MacBook Pro (Iris Plus 650, Retina, 60 Hz). The game uses
the Compatibility renderer everywhere (it must, for the web build). On macOS Godot drives it through Apple's native
OpenGL by default, which Apple deprecated. Measured with `tools/perf/explore_bench.tscn` (a real dungeon run, five
rooms, the witch walking a fixed loop):

- vsync is not honoured: the game runs at about 115 fps with frame times jumping between 4 and 14 ms, while physics
  (the witch) ticks at 60 Hz. On a 60 Hz panel this shows as judder: the witch's on-screen step changes by 5 to 8 px
  from one frame to the next while walking.
- Apple's GL driver compiles shader variants at first draw (sampled: `glCompileShader` and the Intel driver's
  `ProgramPipeline` inside `glDrawElements`) and cannot store program binaries, so Godot's shader cache cannot help:
  on every launch, entering a room freezes the first frame for 0.4 to 1.1 s and walking into view of new props
  freezes for 0.3 to 0.6 s.

The scenes themselves are cheap (about 60 draw calls, 1.2k to 1.9k primitives, physics under 2 ms, no shadows, no
post effects). The Mobile renderer over MoltenVK also fixed both problems, but it would make the desktop look differ
from the web build and uses more memory. ANGLE keeps the same renderer and shaders.

## Decision

Set `rendering/gl_compatibility/driver.macos = "opengl3_angle"`: on macOS the Compatibility renderer runs on ANGLE's
Metal backend. Godot falls back to native OpenGL by itself if ANGLE cannot start (`fallback_to_native`, on by
default). The web build and Windows/Linux keep their drivers, and the renderer stays `gl_compatibility` everywhere.
To compare or switch back: Project Settings > Rendering > GL Compatibility > Driver (macOS), or per run
`--rendering-driver opengl3`.

## Consequences

- Exploring is locked to 60 fps (p95 frame time about 17 to 18 ms, on-screen jerk about 0.3 px); room entry costs
  25 to 95 ms on the first frame and the in-room hitches are gone.
- ANGLE stores program binaries, so shaders compile once per machine (the very first launch has one long first frame,
  about 3 s on the Intel Mac) and load from `user://shader_cache` afterwards.
- ANGLE costs more CPU per frame than native GL (uncapped about 13 ms vs 4 ms per frame on the Intel Mac), so the
  headroom at 60 fps is smaller; heavier 3D scenes should be measured with the bench before they land.
- Same renderer and shaders, so the image is unchanged.
- A future macOS export must ship ANGLE (macOS export option `application/export_angle`, Auto by default). There is
  no macOS export preset yet, so this is unverified.
