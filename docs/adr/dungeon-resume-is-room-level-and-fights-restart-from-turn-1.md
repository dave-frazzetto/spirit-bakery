---
type: Architecture Decision Record
title: Dungeon resume is room-level and fights restart from turn 1
description: A dungeon save restores the run at room level; a fight in progress restarts from turn 1 with the HP it started with (implemented in PR 2).
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-15T15:49:50Z
status: stable
lifecycle: accepted
deciders: []
---

# Dungeon resume is room-level and fights restart from turn 1

## Status

Accepted. Implemented in slice 2 (slice 1 continues a dungeon save in the bakery with the run abandoned).

## Context

A dungeon run holds a lot of live state (deck copy, HP, bones, Obi level, visited nodes, perks used, wells fed,
shop stock, rng, gathering spots) and a fight holds far more (hands, piles, statuses, enemy intents). Saving a fight
mid-turn would couple the save to the whole combat engine.

## Decision

A run saves its `RunState` at room level (`RunSave`, the `scene.data` of the dungeon entry): deck, HP, base max HP,
bones and Obi level, current node, visited nodes, used perks, gains, wells fed, shop stocks and removals, rng, the
current room's gathering spots and defeated enemies, the once-per-run story records, and whether the room's arrival
lines finished. The map is saved as its layout scene path and rebuilt. Max HP is recomputed from the stars lit now.

- The rng seed and state are saved as strings (they are 64-bit ints, a JSON number holds 53 bits), so the next rolls
  match an uninterrupted run.
- A cauldron-merged card has no resource path: it is saved as its recipe (`{"first", "second"}, SAVE_VERSION 2`, nested) through
  `CardRefs`, rebuilt with `CardMerger.merge` (`CardData.merged_from`).
- A fight is checkpointed when it starts (run block, room block, enemy and seed, all already encoded). Any save during
  the fight or its closing dialogue writes the checkpoint, so Continue restarts the fight at once from turn 1 with the
  HP, deck and seed it started with, and never grants a free win.
- An Obi level-up offer on screen is saved with its cards; one not yet shown is generated from the restored rng.
- Overlays close on resume; the witch resumes at the room's spawn point.
- The data is validated at launch (ADR `save-scenes-validate-their-resume-data-at-launch-through-a-core-registry`); a
  run that does not decode is dropped and Continue opens the bakery.

## Consequences

The save stays small and the combat engine knows nothing about saving. A player quitting mid-fight redoes that fight.
Layout edits (a moved bush, a renamed enemy) are tolerated: unknown room entries are ignored; unknown map nodes or
missing cards drop the run. Saves are not migrated.
