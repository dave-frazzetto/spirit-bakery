---
type: Architecture Decision Record
title: Sequence combinations narrow as the sequence grows
description: A card extends the sequence when all player entries plus it still form at least one allowed combination (ascending, descending, same cost, same kind); CardData gets a Kind, toggles live in CombatSettings, colours in a CardKindPalette.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T19:18:38Z
status: deprecated
lifecycle: superseded
superseded_by: sequence-combinations-link-each-card-to-the-previous-one
deciders: []
---

# Sequence combinations narrow as the sequence grows

## Status

Superseded by `sequence-combinations-link-each-card-to-the-previous-one`.

## Context

PRD `sequence-combinations` replaces the strict ascending rule of SDD 7.3 (recorded in
`combat-engine-instant-resolution-event-log-and-replay-model`) with several combinations: ascending,
descending, same cost and same colour. We had to decide how a sequence "chooses" its combination, where a
card's colour lives, and where the rule and the colours are configured.

## Decision

- **Narrowing set, no locked mode.** `SequenceTracker` stores no "current combination". A card extends when the
  player entries plus the new card satisfy at least one allowed combination (`SequenceTracker.matching()`, a
  static pure function over `SequenceEntry` lists). The set therefore narrows by itself as the sequence grows;
  one or zero player cards match everything. The engine API is unchanged in shape: `would_extend(card)` now takes
  the card, `preview_play` still returns EXTEND / BREAK / UNAFFORDABLE, and `combinations_with(card)` /
  `active_combinations()` name the combinations for the UI. This replaces only the ordering bullet of the
  combat-engine ADR; the replay model is unchanged.
- **Colour is `CardData.kind`** (`ATTACK`, `DEFENSE`, `UTILITY`), an exported enum on the card. `SequenceEntry`
  reads it through its card, so clones and enemy entries need nothing new.
- **Colours are data.** `CardKindPalette` (core/data_types, saved as `data/card_kind_palette.tres`) holds the
  colour and display name of each kind; `CardView`, the sequence entry view and the sequence column read it.
- **Toggles in `CombatSettings`** (`allow_ascending`, `allow_descending`, `allow_same_cost`, `allow_same_kind`),
  copied into the tracker at setup and on `clone()`.
- The column label is computed from the column's own (played-back) entries, not the live engine, so it stays in
  step with the animation like the rest of the view.

## Consequences

- Same-cost and same-colour sequences have no length cap (ascending/descending are capped at six by costs 0 to 5),
  so replay counts can grow longer than before; balance is deferred to the designer.
- The greedy bot still plans ascending chains only; the strong planner explores real engine actions and so uses
  every combination. Balance sims and playthrough seeds may shift and are re-picked when they fail.
- `last_player_cost()` stays for tools and tests; new code should ask `would_extend(card)`.
- Test cards from `combat_test_kit.gd` get a kind derived from their cost unless one is given, so old tests that
  relied on breaks between different costs keep their meaning.
