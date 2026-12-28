---
type: Architecture Decision Record
title: Scenery wears the muted ramps and vivid colours are kept for what matters
description: The palette gains two muted ramps, Earth and Moss (12 ramps, 48 colours; none of the first 40 changes); scenery and backgrounds use the muted ramps, vivid ramps are kept for characters, magic, danger, food, light and the UI.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-28T17:00:26Z
status: stable
lifecycle: accepted
deciders: []
---

# Scenery wears the muted ramps and vivid colours are kept for what matters

## Status

Accepted

## Context

The colours of the owner's reference pictures (Miro board: 18 of Spirited Away, 6 of Made in Abyss) were measured against
the palette. The references are mostly warm greys, browns and mossy greens, with small strong accents. The palette had no
warm grey and no muted green: its greys lean purple or blue, its greens are teal, emerald and lime. Redrawn in the 40
colours, moss turned teal and orange, and dark wood and rock split into navy and orange-brown. The planned dead trunks,
stakes, gravestones and plants (Trello #151, #138) need exactly those colours.

## Decision

- **Two ramps are added to `concept_art/color_palette/spirit-bakery.gpl`: "Earth"** (bark, gravestones, soil, old wood)
  **and "Moss"** (plants, lichen, overgrowth). 12 ramps of 4, 48 colours. None of the first 40 changes.
- **Scenery and backgrounds use the muted ramps:** Earth, Moss, Dungeon cold, Bakery warm and Neutral.
- **Vivid ramps are kept for what the player should look at:** characters, magic, danger, food, light and the UI. A thing
  in the scenery that gives light may use them for its light.
- **Moss is not the brew.** The ramp "Green" keeps its meaning (brew, good zone); plants never use it.
- Purple, pink and blue stay although the references hardly have them: they are the witch, the links and Obi.

## Consequences

- The share of reference pixels with no close colour falls from 16% to 1% (Spirited Away) and from 19% to 2% (Made in
  Abyss). Measured on small previews: the eight values are a start, to be tuned by eye in the test room (#151).
- Art already in the palette stays valid. Scenery drawn before this rule follows it when it is next redrawn. The abyss
  background keeps its look until its own pass.
- Rejected: replacing vivid ramps (they carry the game's identity and the colour meanings); more ramps for dusty pink or
  pale teal (small in the references, no use in the game yet).
