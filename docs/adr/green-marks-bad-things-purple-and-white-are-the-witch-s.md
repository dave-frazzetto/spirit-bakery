---
type: Architecture Decision Record
title: Green marks bad things, purple and white are the witch's
description: Jinx smoke, the jinxed wisp and the Substance are green, nothing good is shown in green, and the shared cauldron brew, glow and bubbles are purple
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-25T15:43:01Z
status: stable
lifecycle: accepted
deciders: []
---

# Green marks bad things, purple and white are the witch's

## Status

Accepted

## Context

The timing bar drew Good in green while the cauldron's brew, the jinx smoke, the jinxed wisp and the Substance used
green and purple the other way round. A jinx bleeding into a green brew cannot be seen (SDD 14).

## Decision

- Green is the enemies' colour and the colour of bad things: the jinx smoke, the jinx ranges of the gauges, the jinxed
  wisp on pastries, the Substance icon. Nothing good is shown in green (gauge zones, the ring, celebrations).
- Purple and white are the witch's: the shared `Cauldron`'s brew, glow and bubbles are purple by default (dull purple
  when cold), so every cauldron follows (Pastry Time, the kitchen, the save icon, the boot screen).

## Consequences

- New UI and art must not use green for success or a good state.
- The jinx shows as green blots growing in the purple brew, not a blend: blending purple with green goes grey.
- Art not redrawn yet keeps old colours (the Substance Souffle icon, the story sketches' violet Substance).
