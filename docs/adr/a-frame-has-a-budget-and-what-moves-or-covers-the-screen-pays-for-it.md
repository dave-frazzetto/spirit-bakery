---
type: Architecture Decision Record
title: A frame has a budget, and what moves or covers the screen pays for it
description: The web build has a measured frame budget for a simple laptop and a phone, checked with tools/perf/web_bench.mjs; nothing hidden works, full-screen layers and draw calls are limited, and the dungeon has no bloom
tags: []
generated:
  by: arkouda/0.8.0
  at: 2027-01-01T21:03:13Z
status: stable
lifecycle: accepted
deciders: []
---

# A frame has a budget, and what moves or covers the screen pays for it

## Status

Accepted

## Context

The web build lagged on phones and simple laptops (Trello 187), and every slice added something that moves. Measured in headless Chrome on
the real graphics chip (`docs/performance/README.md`), the small animations were not the cause: birds, eyes, stars and enemy frames cost
next to nothing. Dear were things over the whole screen on sharp laptop screens (fog layers, cave rock, bloom), cauldrons drawn with
hundreds of draw calls, 3D drawn behind opaque screens, and work nobody sees: the save icon's invisible cauldron bubbled on every screen.

## Decision

- A frame has a budget for a simple laptop and for a phone, with ten rules, in `.claude/rules/performance.md` (loaded in every session).
  A change that could cost something is measured before and after with `tools/perf/web_bench.mjs`.
- Hidden things sleep; billboards, shadows, glows and stars place themselves only when an input changed; `Cauldron` draws through
  `ShapeBatch`; the edge fog's upper layers have no mesh over the floor; rock in the bright fog has an unlit shader; the espresso game turns
  the 3D off, and so does the level-up screen, whose background is now opaque (owner's choice).
- The dungeon has no bloom in any biome (`AbyssLook.glow_enabled`, off): about 6 ms on a sharp laptop screen. Lamps and flames keep
  their drawn glows, and phones never had bloom. The first-use warm-up then needs half its variants.

Rejected: 3D at a lower resolution on sharp screens (same gain in the forest, but it blurs the pixel art and slows the cafe); two fog layers
on desktop and fewer cauldron pictures (too little gain); cutting birds, eyes or grass (nothing to gain); skipping Emscripten's
scissor question (its gain was an artefact of Chrome's throttle).

## Consequences

- The forest, the caves and fights look very slightly less soft round bright things. One tick in a biome's look brings bloom back; the
  warm-up then covers both ways again.
- The budget rests on one Intel Mac. A phone's frame rate can only be read on a phone (`?perf=1`).
- The spell book is still over the budget on sharp screens; building the next room still stops the game for about half a second.
