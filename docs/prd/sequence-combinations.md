---
type: Product Requirements Document
title: Sequence combinations
description: Sequences extend by poker-like combinations (ascending, same cost, same colour), with cards coloured attack/defense/utility.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T19:18:38Z
status: stable
lifecycle: approved
owner: []
decisions: [descending-combination-switched-off, sequence-combinations-link-each-card-to-the-previous-one, combat-engine-instant-resolution-event-log-and-replay-model]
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
colour (its kind: attack, defense or utility). Each new card is compared with the previous player card only:
if any combination links the two it extends the sequence, otherwise it breaks it. Every combination is
available at every step, so one sequence can mix them.

## Requirements

- R1. Three combinations, each between a new card and the previous PLAYER card (enemy entries are ignored):
  - **Ascending**: it costs more, by at most the cost step (1).
  - Descending (it costs less, by at most the cost step) is implemented but **switched off**.
  - **Same cost**: it costs the same.
  - **Same colour**: it has the same kind.
- R2. A played card extends the sequence when at least one allowed combination links it to the previous player
  card; otherwise the sequence breaks (enemy entries cleared too) and the card starts a new one. An empty
  sequence (or one with only enemy entries) accepts any card.
- R3. Combinations mix freely: earlier cards never restrict which combinations the next card may use
  (e.g. costs 1, 2, 2, 3 are valid whatever the colours).
- R4. Every card has a kind, edited in the inspector: **Attack** (orange), **Defense** (blue), **Utility** (purple).
  All existing cards are assigned one. The colours are designer data, not code.
- R5. Cards show their colour everywhere a `CardView` is used (hand, rewards, piles, deck picker) and name their
  kind; sequence entries are tinted by the card's colour.
- R6. While dragging a card over the sequence, the hint says whether it extends or breaks and which
  combinations link it. The sequence column shows what the next card needs (the costs and the colour that fit).
- R7. Each combination can be switched off, and the cost step changed, in `data/combat/combat_settings.tres`.
- R8. Bots, look-ahead clones and the test scene keep working with the new rules (legal play only; strength is not
  a requirement of this slice).

## Non-Goals

- Balance: card costs, enemy numbers, seeds of the balance sims and their thresholds are not retuned here (the
  designer will do a balance pass). Bots are not made smarter about combinations.
- Bonuses per combination (e.g. a same-colour sequence dealing extra damage), mixed or "wild" cards, straights
  that wrap around, or combinations of enemy entries.
- New card art: colours tint the existing placeholder card frame.

## Success Metrics

- Every combination, the mixing, the break, the cost step and each settings toggle are covered by unit tests; the scene
  hint and column label by an integration test; the full test suite passes.
- In play, the player can chain hands like costs 2, 2, 3, 2, or any run of attack cards, which were breaks before.

## Open Questions

- Should longer or rarer combinations pay a bonus? Left to the balance pass.
- Should utility cards act as wild colours? Not in this slice.
