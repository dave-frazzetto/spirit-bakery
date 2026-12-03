---
type: Architecture Decision Record
title: Grimoire lists every card by scanning data/cards
description: The Grimoire (main menu) shows every CardData .tres in data/cards, found with ResourceLoader.list_directory at runtime, instead of a hand-kept catalog Resource; filtering and sorting live in the node-free GrimoireQuery.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-03T21:17:51Z
status: stable
lifecycle: accepted
deciders: []
---

# Grimoire lists every card by scanning data/cards

## Status

Accepted

## Context

The main menu gets a Grimoire where the player browses every card in the game. Cards are one `.tres` each in
`data/cards` (added by hand or by the card importer), and there is no list of all cards: the starter deck and the
reward pool each hold only a subset. A browser that needs its own list would drift every time a card is imported.

## Decision

- `features/grimoire` (scene id `grimoire`) loads every `CardData` in its exported `cards_dir` (default
  `res://data/cards`, not recursive) with `ResourceLoader.list_directory`, which also lists remapped resources in
  exported builds (web).
- Search, school / kind / rarity filters and the sort order are a node-free `GrimoireQuery` (unit-tested on
  in-memory cards); the scene shows `CardView`s in an `HFlowContainer` and a detail panel (large card, flavour text,
  `KeywordGlossary` entries). It is read-only and never touches `GameState`.

## Consequences

- A new card file shows up in the Grimoire with no extra step.
- Every `CardData` in the folder is shown, including enemy-only cards such as Spore; hiding one later needs a flag on
  `CardData` or a separate folder.
- A card saved outside `data/cards` is not shown.
