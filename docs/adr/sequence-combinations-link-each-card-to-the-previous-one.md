---
type: Architecture Decision Record
title: Sequence combinations link each card to the previous one
description: 'A card extends the sequence when any allowed combination links it to the previous player card: cost one step up or down, same cost or same colour; combinations mix freely.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T20:25:57Z
status: stable
lifecycle: accepted
deciders: []
---

# Sequence combinations link each card to the previous one

## Status

Amended by [sequence-entries-carry-a-chain-cost-and-one-live-cost-function](sequence-entries-carry-a-chain-cost-and-one-live-cost-function.md): links compare chain costs.


Accepted. Supersedes `sequence-combinations-narrow-as-the-sequence-grows`.

## Context

The first design required the whole sequence to satisfy one combination, so the choices narrowed as it grew.
The owner wants every combination available at every step, with free mixing. Taken literally with
"ascending = any higher cost" and "descending = any lower cost", every cost relation would link and a sequence
could never break, so ascending and descending need a limit.

## Decision

- A card extends the sequence when at least one allowed combination links it to the **previous player card
  only** (`SequenceTracker.links`): ascending or descending by at most `cost_step`, same cost, or same colour.
- The step is `CombatSettings.max_cost_step` (default 1), copied into the tracker at setup and on `clone()`.
- Everything else from the superseded record still holds: `CardData.kind`, `CardKindPalette`, the
  `allow_*` toggles and enemy entries being ignored.
- The sequence column shows what fits next (costs and colour), computed from its own played-back entries and
  the tracker's rules.

## Consequences

- A break needs a cost jump larger than the step AND a different colour.
- No combination caps the length of a sequence any more, not even ascending or descending (a sequence can
  climb and fall repeatedly), so replay counts can grow without limit; balance is the designer's pass.
- With a step of 5 and ascending and descending on, nothing can break.
