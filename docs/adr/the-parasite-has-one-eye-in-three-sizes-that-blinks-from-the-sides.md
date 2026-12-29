---
type: Architecture Decision Record
title: The parasite has one eye in three sizes that blinks from the sides
description: 'The parasite''s eye is one fixed drawing in three sizes (9, 13 and 17 pixels): round, yellow, with an upright almond pupil and a dark outline; its lids close from the sides. The exact pixels live in concept_art/parasite_eye.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-29T15:24:21Z
status: stable
lifecycle: accepted
deciders: []
---

# The parasite has one eye in three sizes that blinks from the sides

## Status

Accepted

## Context

The yellow eye marks the parasite everywhere in the abyss, and the owner wants some infected decorations to blink. Until now
each drawing had its own eye: the scenery's were slits of 5 and 7 pixels that read as two yellow bars, the ones on enemies
and growths were different again. The owner asked for one exact eye in small, medium and large (Trello #156), saw a rounded
eye and two triangular ones, and chose the rounded one with a larger pupil and a blink from the sides (2026-12-29).

## Decision

- One eye in three sizes, outline included: 9x9, 13x13 and 17x17 pixels. Round, yellow, an upright almond pupil at least 3
  pixels wide, a dark outline, light from the top left.
- Three frames: open, halfway, closed. The lids close from the left and the right and meet in an upright seam.
- About a quarter of a second per blink, every 4 to 9 seconds, each eye at its own moment.
- The exact pixels are in `concept_art/parasite_eye/` (`parasite_eye.txt` with palette names, and one strip per size). The
  rule is in `.claude/rules/art.md`, "The parasite's eye".

## Consequences

- Nobody designs this eye again: a script or a hand drawing copies the pixels.
- The eyes in today's drawings and `tools/art/scenery/parasite.gd` still have the old shape until the blink is built.
- The small eye is larger than before, so small growths have to grow with it, take a smaller eye or go without.
