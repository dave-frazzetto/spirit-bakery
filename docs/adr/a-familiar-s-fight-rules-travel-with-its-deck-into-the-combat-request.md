---
type: Architecture Decision Record
title: A familiar's fight rules travel with its deck into the combat request
description: A deck carries a FamiliarRules resource into CombatRequest.rules; the engine picks the meter, the sacrifice and the healing rule from it, never from card names; Oni's cards live in data/cards/oni
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-26T14:37:15Z
status: stable
lifecycle: accepted
deciders: []
---

# A familiar's fight rules travel with its deck into the combat request

## Status

Accepted

## Context

Oni, the second familiar, fights by other rules than Obi: a Fear meter instead of Moonlight, health sacrificed for mana
instead of cards, and heals that only restore recently lost health. More familiars will follow.
`CombatRequest.familiar` only picks what is drawn, and the Combat Test never set it.

## Decision

- `FamiliarRules` (`core/data_types/`) is a Resource holding which meter, which sacrifice and which healing rule apply,
  with their numbers (`data/combat/oni_rules.tres`).
- A `DeckData` carries its rules; the host copies them into `CombatRequest.rules`. No rules means Obi's, unchanged.
- The engine and the scene ask the rules, never a card name, a school or the familiar id.
- Oni's cards live in `data/cards/oni/`. The reward pool, the Grimoire, the Combat Test's "All cards" deck and the data
  tests scan only `data/cards/*.tres`, so Obi's content cannot pick them up.
- Haunt is a status that `persists`; the engine ticks it at the start of its owner's turn.

## Consequences

- A new familiar is a new rules resource, its cards and a preset deck. A new kind of meter or sacrifice is a new enum
  value and its engine branch.
- Oni's cards are not listed in the Card Lab, the CSV importer, the debug menu or the Grimoire; they are edited in the
  Inspector. Bringing her into those screens belongs to the slice that lets the player choose her.
- Dungeon runs do not pass rules yet: choosing Oni outside the Combat Test must hand them to the request, and decide
  what Obi's saved run and star chart mean for her.
