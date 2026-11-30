---
type: Product Requirements Document
title: Spirit Bakery first prototype
description: 'Vertical slice: bakery, dungeon node map with perks, and sequence-based deck-building combat, playable end to end with placeholder art.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T13:02:08Z
status: stable
lifecycle: approved
owner: []
decisions: [feature-folders-and-autoloads, scene-routing-payloads, effect-library-resources, dialogic-and-gut-plugins, placeholder-visuals-artview]
---

# Spirit Bakery first prototype

## Status

Approved

## Problem

The team needs a playable vertical slice of Spirit Bakery to test whether the sequence-replay card combat, the dungeon node map and the bakery crafting loop are fun together, and a codebase several developers can extend in parallel.

## Requirements

The full specification is `SDDs/1_First Prototype Technical Design Document.md` (sections 6 to 11, with section 11 winning on conflicts). In short:

- Main menu, intro (Dialogic), bakery kitchen with recipe panel and inventory, dungeon five-level fixed node map with combat, campfire, cauldron and altar nodes.
- Sequence-based deck-building combat built from encounter `.tres` data, with the starter deck, reward pool and three enemies of SDD 7.11.
- Full loop New Game -> intro -> bakery -> dungeon -> bakery, mouse only, placeholder art.
- Automated tests for combat rules and playthroughs in `tests/`.

## Non-Goals

- 2.5D walkable world, hand-drawn art, procedural dungeon, bedroom and school day, orders, customers and gold, saving to disk.

## Success Metrics

- Every stage checklist in SDD 11.5 is verified by automated tests with no script errors or soft locks.
- The fixed example combat lasts about 4 to 5 turns when played well and is losable.

## Open Questions

- What crafted goods are used for (orders, customers, gold, upgrades).
- Art direction details: reference sheets for Obi and the witch.
