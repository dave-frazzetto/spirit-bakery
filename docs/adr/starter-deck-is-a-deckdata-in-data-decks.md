---
type: Architecture Decision Record
title: Starter deck is a DeckData in data/decks
description: NewGameConfig.starting_deck references a DeckData (data/decks/starter.tres) instead of holding its own card array.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-01T13:30:39Z
status: stable
lifecycle: accepted
deciders: []
---

# Starter deck is a DeckData in data/decks

## Status

Accepted

## Context

The starting deck was a card array inside `data/new_game.tres`, while the other decks were `DeckData` files in `data/decks/`. Designers looked for the starter deck next to the other decks and did not find it.

## Decision

- The starter deck is a `DeckData` resource, `data/decks/starter.tres`.
- `NewGameConfig.starting_deck` references it; `get_starting_cards()` returns a fresh copy of its cards. The path is not hardcoded, so New Game can point at another deck in the Inspector.
- The combat test scene keeps its "Starter deck (new game)" entry and leaves that deck out of the preset list.
- This refines `feature-folders-and-autoloads`: new-game values still come from `data/new_game.tres`.

## Consequences

All decks share one format and folder. Code reads the starting cards through `get_starting_cards()`.
