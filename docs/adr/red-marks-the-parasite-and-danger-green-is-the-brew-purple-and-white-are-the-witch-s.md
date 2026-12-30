---
type: Architecture Decision Record
title: Red marks the parasite and danger, green is the brew, purple and white are the witch's
description: 'Red is the parasite''s colour and danger (jinx, Substance, Spore, Poison); every cauldron brew is green, so are good meter zones, and green is no longer a bad colour; purple and white stay the witch''s; palette ramps renamed Parasite red and Green'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-26T17:58:42Z
status: stable
lifecycle: accepted
deciders: []
---

# Red marks the parasite and danger, green is the brew, purple and white are the witch's

## Status

Accepted. Supersedes `green-marks-bad-things-purple-and-white-are-the-witch-s`. Extended by
`usable-things-carry-one-white-star-that-flashes-now-and-then`: purple and white also mean friendly and usable. Amended
by `dreams-cards-are-white-spell-pages-and-a-symbol-names-the-kind`: red no longer marks attack cards.

## Context

The superseded ADR made green the colour of the enemies and of every bad thing, and turned the cauldron's brew purple
because a green jinx cannot be seen in a green brew. Since then the hand-drawn Strange Creature wears its parasite in the
palette's reds, the gauges already show danger in red, and the owner wants the classic green cauldron back (Trello #125
and #126).

## Decision

- **Red is the parasite, and danger.** The jinx (bleed, smoke, wisp, texts), the Substance and the Substance Souffle, the
  Spore card and the spore overlay, Poison (its badge and its damage number) and a meter's danger range use the ramp
  "Parasite red". Attack cards keep the same ramp.
- **Green is every cauldron's brew and a meter's good zone.** Brew and glow are Green base, bubbles light, a cold brew
  shadow. Green is not a bad colour any more: older UI that shows a good thing in green stays as it is, nothing is
  waiting to be recoloured.
- **Purple and white are the witch's**, her magic included: the flare of a hex spreads purple through the green brew
  (`Cauldron.magic_mix`).
- The palette's ramps "Attack red" and "Parasite green" are renamed "Parasite red" and "Green"; their hex values do not
  change.
- Reds that stand together differ by shade: the Spore card is Parasite red shadow beside brighter attack cards, a Poison
  number is Parasite red shadow with a light rim beside ordinary damage.

## Consequences

- Red and green (or purple) are never blended or laid over each other in the brew, that goes brown: the jinx is blots with
  a dark red edge, and one glow fades out before the other grows in.
- A pot that must read as red (the save icon after a failed write) turns red through `Cauldron.jinx_mix`; a red `modulate`
  over the green brew comes out brown.
- The jinx wisp is two curling ribbons of smoke: round puffs read as cherries once red.
- A builder that asks the palette for the old ramp names gets magenta and an error.
- Toad Eyes, leaves, healing and check marks stay green, with no meaning attached.
