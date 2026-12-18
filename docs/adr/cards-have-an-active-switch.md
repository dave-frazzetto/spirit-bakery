---
type: Architecture Decision Record
title: Cards have an active switch
description: 'Every card has an Active switch: an inactive card never reaches players, its copies drop out of saves and runs, the debug menu and the Combat Test still list it; it replaces the Card Lab''s planned and proposal cards'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-18T08:28:13Z
status: stable
lifecycle: accepted
deciders: []
---

# Cards have an active switch

## Status

Accepted

## Context

Planned and proposed cards lived only in the Card Lab's CSV (`tools/card_lab/design.csv`), outside the game. They could
not be opened in the Godot Inspector, tried in the Combat Test or put in a deck, and the Card Lab had to keep a second
kind of card next to the real `.tres` files. The owner wants one kind of card with a switch instead.

## Decision

- Every card has an **Active** checkbox (`CardData.active`, default on), right after its name in the Inspector, the
  Card Lab table and the card CSV (`active` column: yes / no, blank = yes). Every card that existed stays active.
- `CardData.is_active()` is the rule: a hexed card follows its base card, a cauldron card is active only when both halves
  are, a spored copy follows its original.
- An inactive card never reaches players: not in reward offers or the bone shop stock (`RewardPool`, also for injected
  cards), not in the Grimoire (`CardLibrary.load_cards`), not in a new game's starter deck or the prologue deck.
- The debug menu's Cards tab and the Combat Test's "All cards" deck still list inactive cards, marked inactive, so they
  can be tried.
- Copies of inactive cards disappear: `SaveReader.deck()` and `SaveReader.cards()` drop them quietly when a save loads
  (the bakery deck, a run's deck, a pending offer, a bone shop stock). A card that is gone or broken still refuses the
  save as before.
- "In reward pool" stays and keeps its meaning for active cards; inactive beats it.
- In the Card Lab the "planned" and "proposal" statuses go away; the filter is All cards / Active / Inactive; New card and
  Duplicate make inactive cards.

Rejected:

- Keeping planned cards outside the game, in the CSV only: two kinds of card, and no way to try one in a fight.
- Folding "In reward pool" into Active: they mean different things (a starter card is active but never offered).
- Keeping old copies of an inactive card in saves: this is a prototype, and a card that is switched off should vanish
  everywhere rather than linger in a deck.

## Consequences

- A designer makes a new card inactive, tries it in the Combat Test, then ticks Active to ship it, all on the one `.tres`.
- Switching a card off quietly removes it from players' saved decks and runs; switching it on again does not bring those
  copies back.
- A saved offer may come back shorter, or empty (then a fresh offer is rolled for that level). A run whose whole deck was
  inactive is refused as an empty deck and the player drops to the bakery.
