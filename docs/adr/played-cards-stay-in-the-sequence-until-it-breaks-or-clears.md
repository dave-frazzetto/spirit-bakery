---
type: Architecture Decision Record
title: Played cards stay in the sequence until it breaks or clears
description: A played card enters the sequence and goes to the discard pile only when the sequence breaks or clears at end of turn, so a strong card cannot be redrawn and replayed in the same turn.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T19:25:04Z
status: stable
lifecycle: accepted
deciders: []
---

# Played cards stay in the sequence until it breaks or clears

## Status

Accepted

## Context

PRD `dream-deck` makes the position of a card in the sequence matter (every play replays the whole sequence).
Until now a played card went to the discard pile at once, before its effects
(`turn-scoped-sequence-auto-end-turn-enemy-actions-outside`). With draw effects (Once: draw, Rummage) and a reshuffle
mid-turn, a strong card could be drawn again and played a second time in the same turn, on top of its replays.

## Decision

- `CombatEngine.play_card` no longer appends the card to the discard pile. The card lives in its `SequenceEntry`.
- When the sequence breaks (`SEQUENCE_BROKEN`) or clears at the end of the turn (`SEQUENCE_CLEARED`), the removed
  entries' cards go to the discard pile in sequence order (`_discard_entries`).
- Sacrificed cards still go straight to the discard pile; enemy actions never join the sequence, so they are
  never discarded.

## Consequences

- No same-turn redraw-and-replay of a strong card; the replay is the only way a card fires more than once.
- A reshuffle during the turn shuffles in fewer cards (the ones in the sequence are held back).
- The scene's view state mirrors the engine: it moves the removed entries' cards to the discard pile on
  `SEQUENCE_BROKEN` / `SEQUENCE_CLEARED`, not on `CARD_PLAYED`.
- Deck invariants (hand + draw + discard = deck) must count the sequence's cards too during a turn.
