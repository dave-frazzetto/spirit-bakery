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

Amended 2026-12-30 (the blink is built):

- **The open eye stays in the drawing;** `SceneryArt.eyes` holds its places, found pixel for pixel by a script. `ParasiteEyes` lays
  the halfway and the closed eye over it: one mesh of quads per mesh of scenery, a child of it, so it stands, fades and leaves with
  it. The shader blinks by the clock, so nothing runs per frame and an open eye costs no pixels.
- **How many:** infection and eyes rise together from room to room, on towards the boss (`data/dungeon/infection.tres`). The
  sunken forest and the caves show half of it (`DungeonBiome.infection_multiplier`, amended 2027-01-01, owner, Trello #189):
  eyes on about 1% of the decorations in room 1, 4% in room 5, 10% in room 7.
- **Never on what the witch can use, nor on a gate** (owner): see the amended
  [three biomes](the-dungeon-has-three-natural-biomes-by-depth-and-nothing-in-its-structure-looks-built.md).
- **The red round the eye differs from piece to piece** (owner): the first drawings wore the same ring with little horns.
- Rejected: animated infected drawings (three times the pictures, and the walls are one mesh over one sheet) and a node per eye.

## Consequences

- Nobody designs this eye again: a script or a hand drawing copies the pixels.
- A redrawn piece with an eye needs `tools/art/scenery/write_eyes.gd`; a test fails when a place and its drawing disagree.
- The small eye is larger than before, so small growths have to grow with it, take a smaller eye or go without.
