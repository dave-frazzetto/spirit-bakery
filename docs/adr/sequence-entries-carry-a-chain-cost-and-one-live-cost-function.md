---
type: Architecture Decision Record
title: Sequence entries carry a chain cost and one live cost function
description: A SequenceEntry stores its chain cost, CombatEngine.live_cost is the one mana cost every check uses, and Moon-phase, Ethereal, Fits anywhere, R.E.M. and the Moonrise discount build on them (SDD 6 FR-15..FR-19, FR-28).
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-13T12:49:16Z
status: stable
lifecycle: accepted
deciders: []
---

# Sequence entries carry a chain cost and one live cost function

## Status

Accepted. Amended 2027-01-01 (Trello #194): an X+1 card that opens a sequence costs 0, not 1.

## Context

Cards can now cost something other than the number they link by: R.E.M. costs whatever links next, Fits anywhere links as 0, Moonrise discounts the next play, and Moon-phase pays Moonlight (PRD `dreams-card-pool`, SDD `SDDs/6_dreams_card_pool.md`, FR-15..FR-19, FR-28). Using `CardData.cost` for payment and linking made each of these a special case in `can_play`, the preview, the bots and the UI.

## Decision

- `SequenceEntry.cost` is the entry's CHAIN COST, fixed when it enters (`SequenceTracker.chain_cost_for(card)`: 0 for `fits_anywhere`, previous chain cost + 1 for `dynamic_cost` (0 on an empty sequence, so a 1-cost card follows it), else the card cost); `mana_paid` records what the play cost. Linking compares chain costs.
- `CombatEngine.live_cost(card)` is the one mana cost function (dynamic cost, minus the Moonrise `cost_discount`, minimum 0). `can_play`, `preview_play`, `has_playable_card` (so the auto end of turn), `legal_actions`, the planner and the card UI all use it. The discount lowers mana paid, never the chain cost; `set_cost_discount` sets (never adds), a play uses it up, a sacrifice does not, the end of the turn drops it (`DISCOUNT_CHANGED`).
- Moon-phase (`moon_phase`, `moon_phase_cost`): any card links after it; after each of its resolutions with a later entry it spends Moonlight; when short, `MOON_PHASE_FIZZLED`, the replay finishes, then the sequence breaks. Combinations MOON_PHASE, FITS_ANYWHERE and FOLLOWS_CHAIN are card flags and always active.
- Ethereal: resolves once (later replays skip it whole), stays as a link, and goes to `exile_pile` (`CARDS_EXILED`) when the sequence breaks or clears, with any spore removed.
- `clone()`, the planner and the bots copy the new state (`exile_pile`, `cost_discount`, chain costs).

## Consequences

- Amends [sequence-combinations-link-each-card-to-the-previous-one](sequence-combinations-link-each-card-to-the-previous-one.md) (links now use the chain cost) and the cost handling of the earlier combat ADRs.
- One place to change if costs change again; the UI shows "X+1" for dynamic cost and the live cost of every hand card.
- Alternative rejected: mutating `CardData.cost` per fight, which would break shared Resources.
