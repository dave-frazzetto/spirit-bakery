---
type: Architecture Decision Record
title: Green marks bad things, purple and white are the witch's
description: Jinx smoke, the jinxed wisp and the Substance are green, nothing good is shown in green, and the shared cauldron brew, glow and bubbles are purple; meters read green good, red danger (amended)
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-25T15:43:01Z
status: deprecated
lifecycle: superseded
superseded_by: red-marks-the-parasite-and-danger-green-is-the-brew-purple-and-white-are-the-witch-s
deciders: []
---

# Green marks bad things, purple and white are the witch's

## Status

Superseded by `red-marks-the-parasite-and-danger-green-is-the-brew-purple-and-white-are-the-witch-s` (red is the parasite's colour, the brew is green again; the gauges' green good, red danger stays).

## Context

The timing bar drew Good in green while the cauldron's brew, the jinx smoke, the jinxed wisp and the Substance used
green and purple the other way round. A jinx bleeding into a green brew cannot be seen (SDD 14).

## Decision

- Green is the enemies' colour and the colour of bad things: the jinx smoke, the jinx ranges of the gauges, the jinxed
  wisp on pastries, the Substance (its icon, the Substance Souffle, the first pastry sketches). Nothing good is shown in
  green in Pastry Time (gauge zones, the ring, celebrations), nor in any new or redrawn UI.
- Purple and white are the witch's: the shared `Cauldron`'s brew, glow and bubbles are purple by default (dull purple
  when cold), so every cauldron follows (Pastry Time, the kitchen, the save icon, the boot screen). The dungeon's
  cauldron (its overlay and its placeholder in the room) is drawn apart and wears the same purples.

## Consequences

- New and redrawn UI and art must not use green for success or a good state.
- The jinx shows as green blots growing in the purple brew, not a blend: blending purple with green goes grey.
- Older UI still shows good things in green and follows when it is next touched: the cafe's calm patience clocks and
  their check mark, its open sign and end card, the milk gauge's target band, the `DayHud`'s popularity gain, the
  `CheckMark`, and combat's heal and mana gain colours.

## Amendment (2026-12-25): meters and gauges read green good, red danger

The first web play showed the Heat and Stir gauges were not clear: the zone was near-white and the jinx range green, so
green read as "be here". This amendment narrows the Decision above.

- Meters and gauges use the universal reading: the target zone is green (good), the range past it is red (danger), the
  rest is dim, the marker white with a dark outline, and trouble flashes red. The colours come from the project palette.
- Green stays the colour of bad things in the world: the jinx smoke and the brew it bleeds into, the jinxed wisp, the
  Substance, the enemies. The cauldron does not change.
- This replaces "the jinx ranges of the gauges" (green) and "gauge zones" (never green) in the Decision, and the first
  Consequence does not apply to a meter's safe zone.
- The milk gauge's green target band, listed above as older UI, now follows the rule.
