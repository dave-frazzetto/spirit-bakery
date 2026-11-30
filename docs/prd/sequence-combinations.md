---
type: Product Requirements Document
title: Sequence combinations
description: Sequences extend by poker-like combinations (ascending, descending, same cost, same colour), with cards coloured attack/defense/utility.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T19:18:38Z
status: stable
lifecycle: approved
owner: []
decisions: [sequence-combinations-narrow-as-the-sequence-grows, combat-engine-instant-resolution-event-log-and-replay-model]
---

# Sequence combinations

## Status

Approved

## Problem

The combat sequence only grows when each card costs strictly more than the previous player card (SDD 7.3).
With costs 0 to 5 and a five-card hand, long sequences are rare: a hand of 2, 2, 1 can never chain, and a
sequence that reached cost 4 is almost always broken next turn. The replay reward, the core of the combat,
is reached too seldom, and players have few interesting choices about how to keep a chain alive.

## Approach

Sequences extend by poker-like **combinations** instead of one ascending rule. Every player card gets a
colour (its kind: attack, defense or utility). A card extends the sequence when the player cards already in
it plus the new card still form at least one combination; otherwise it breaks the sequence as before. The
set of combinations a sequence still satisfies narrows as it grows, so the first two cards pick the shape.

## Requirements

- R1. Four combinations, each over the PLAYER cards of the sequence in order (enemy entries are ignored, as before):
  - **Ascending**: each card costs strictly more than the previous one (the old rule).
  - **Descending**: each card costs strictly less than the previous one.
  - **Same cost**: every card has the same cost.
  - **Same colour**: every card has the same kind.
- R2. A played card extends the sequence when the player cards plus the new card still match at least one
  allowed combination; otherwise the sequence breaks (enemy entries cleared too) and the card starts a new one.
  An empty sequence (or one with only enemy entries) accepts any card.
- R3. Combinations are not mixed: the whole player part of the sequence must satisfy one combination
  (e.g. 1, 2, 2 is neither ascending nor same cost, so the second 2 breaks it).
- R4. Every card has a kind, edited in the inspector: **Attack** (orange), **Defense** (blue), **Utility** (purple).
  All existing cards are assigned one. The colours are designer data, not code.
- R5. Cards show their colour everywhere a `CardView` is used (hand, rewards, piles, deck picker) and name their
  kind; sequence entries are tinted by the card's colour.
- R6. While dragging a card over the sequence, the hint says whether it extends or breaks and which
  combinations it would continue. The sequence column shows the combinations the current sequence still matches.
- R7. Each combination can be switched off in `data/combat/combat_settings.tres` for playtesting.
- R8. Bots, look-ahead clones and the test scene keep working with the new rules (legal play only; strength is not
  a requirement of this slice).

## Non-Goals

- Balance: card costs, enemy numbers, seeds of the balance sims and their thresholds are not retuned here (the
  designer will do a balance pass). Bots are not made smarter about combinations.
- Bonuses per combination (e.g. a same-colour sequence dealing extra damage), mixed or "wild" cards, straights
  that wrap around, or combinations of enemy entries.
- New card art: colours tint the existing placeholder card frame.

## Success Metrics

- Every combination, the narrowing, the break and each settings toggle are covered by unit tests; the scene
  hint and column label by an integration test; the full test suite passes.
- In play, the player can chain hands like 2, 2, 2 or 4, 2, 1 or three attack cards, which were breaks before.

## Open Questions

- Should longer or rarer combinations pay a bonus? Left to the balance pass.
- Should utility cards act as wild colours? Not in this slice.
