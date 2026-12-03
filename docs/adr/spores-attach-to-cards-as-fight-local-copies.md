---
type: Architecture Decision Record
title: Spores attach to cards as fight-local CardData copies
description: 'A spore is attached by replacing a pile card with a duplicate() of its CardData that carries runtime-only spore fields; the plain card goes back to the discard pile, so shared Resources are never mutated.'
tags: [combat, spores, dream-deck, engine]
generated:
  by: arkouda/0.8.0
  at: 2026-12-03T07:45:14Z
status: stable
lifecycle: accepted
deciders: [owner]
---

# Spores attach to cards as fight-local CardData copies

## Status

Accepted (owner feedback after the first dream deck playtest).

## Context

Spores used to be junk cards shuffled into the witch's piles (`AddCardsEffect`). The owner asked for spores that
attach to a random card of the deck instead: the card shows a parasite overlay, playing it also triggers the spore,
it can still be sacrificed, and the spore falls off whenever the card goes to the discard pile (PRD `dream-deck`,
"Spores"). The engine's piles are `Array[CardData]` holding the shared `.tres` Resources, so two copies of a card
in the deck are the same object: per-card state cannot be keyed by the Resource, and shared Resources must never
be mutated at runtime.

## Decision

- `AttachSporesEffect` (spore card + count) calls `EffectContext.attach_spores` (a charmed enemy's spores
  scatter), which calls `CombatEngine.attach_spores`.
- The engine picks a random pile slot without a spore (draw pile first, then the hand) and replaces the card with
  `card.with_spore(spore)`: a `duplicate()` whose runtime-only (non-exported) fields `spore` and `spored_from`
  are set. It records `SPORE_ATTACHED` (`card`, `hand_index` -1 for the draw pile).
- `play_card` of a spored card records `SPORE_TRIGGERED` and resolves the spore card's effects once, from the
  witch, before the card enters the sequence; replays do not trigger it again.
- Every move to the discard pile goes through `CombatEngine._discard`, which stores `card.without_spore()`, so
  the spore falls off on a break, a clear or a sacrifice.
- `CardView` draws the parasite overlay when `card.is_spored()`; the keyword glossary adds "Spores" to its tooltip.

## Consequences

- No shared Resource is changed and the run deck never sees spores (they are fight-local, like the old junk).
- Clones for bots and previews copy the piles as before; spored copies are immutable after creation, so sharing
  them between clones is safe. Bots weigh the self-damage through the normal look-ahead.
- `AddCardsEffect` stays as a generic effect but no enemy uses it now.
- A spore attached to a hand card changes that hand slot; the view rebinds it from `SPORE_ATTACHED`.
