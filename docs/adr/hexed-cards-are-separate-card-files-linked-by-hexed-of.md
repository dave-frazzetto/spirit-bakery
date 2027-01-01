---
type: Architecture Decision Record
title: Hexed cards are separate card files linked by hexed_of
description: A hexed card is its own CardData in data/cards/hexed (CSV row with hexed and hexed_of), so a hexed copy saves as a path and combat needs no change.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-15T19:45:31Z
status: stable
lifecycle: accepted
deciders: []
---

# Hexed cards are separate card files linked by hexed_of

## Status

Accepted. Amended 2027-01-01: only the cards of the starter deck have a hexed version.

## Context

A hexed copy lives in the permanent deck, is saved with it and is played by the combat engine. The engine, the save
codec (`CardRefs`: a card is its resource path) and every card view already work on `CardData` resources.

## Decision

A hexed card is its own `CardData` file in `data/cards/hexed/<base>_hexed.tres`, written by the card importer from a CSV
row with `hexed = yes` and `hexed_of = <base id>` (`CardData.hexed`, `CardData.hexed_of`). It may share its base card's
display name (the importer, the Grimoire and the tests exempt hexed rows from the unique-name rule). `CardHexes`
(`core/day/`) finds the hexed version of a base card by scanning that folder, swaps a deck copy for it and prices the
hex. Lists that hide tokens also hide `hexed` cards. The border is a shader on a `HexBorder` child of `CardView` (since ADR `card-faces-are-drawn-by-one-shader-with-foil-by-rarity`, the frame of the card face shader).

Only the cards of the starter deck (`data/decks/starter.tres`) have a hexed version (owner's rule, tested in `test_card_hexes`);
the other twelve files were deleted. A save that names a deleted one loads the plain card (`CardRefs.plain_if_gone`).

## Consequences

- No save shape change and no combat change: a hexed copy is just another card path.
- Adding or rebalancing a hexed version is a CSV edit; a base card without one cannot be hexed.
- A base card's numbers and its hexed version's are kept in step by hand in the CSV.
- Every place that lists cards from `data/cards` must skip `hexed` (the folder scan is not recursive, plus the flag).
