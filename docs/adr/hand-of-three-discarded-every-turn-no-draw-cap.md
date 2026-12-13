---
type: Architecture Decision Record
title: Hand of three discarded every turn, no draw cap
description: hand_size is 3, the whole hand is discarded at the end of every turn (HAND_DISCARDED) and the per-turn effect draw cap is removed; supersedes the draw-cap part of the combat balance ADR (SDD 6 FR-6).
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-13T12:49:16Z
status: stable
lifecycle: accepted
deciders: []
---

# Hand of three discarded every turn, no draw cap

## Status

Accepted

## Context

The first balance pass drew a hand of five that stayed, with a cap of eight effect draws a turn so draw loops could not run away (see [combat-balance-bots-tuned-enemy-numbers-and-draw-cap](combat-balance-bots-tuned-enemy-numbers-and-draw-cap.md)). The Dreams pool (PRD `dreams-card-pool`, SDD `SDDs/6_dreams_card_pool.md`, FR-6) is built around a small hand that is played out each turn.

## Decision

- `CombatSettings.hand_size` is 3. The whole hand is discarded at the end of every turn, after `SEQUENCE_CLEARED` and the Ethereal exile, as one `HAND_DISCARDED` event (`cards`, `amount`; only when the hand was not empty). Each card goes through `_discard`, so spores fall off.
- `CombatSettings.max_effect_draws_per_turn`, `CombatEngine.effect_draws_this_turn`, the `from_effect` parameter of `draw_cards` and the `DRAW_CAPPED` event are removed; draws are bounded only by the piles.

## Consequences

- Supersedes the draw-cap part of [combat-balance-bots-tuned-enemy-numbers-and-draw-cap](combat-balance-bots-tuned-enemy-numbers-and-draw-cap.md) (that ADR was already superseded for its numbers).
- Unplayed cards are lost for the turn, so hand size and cost choices matter; the auto end of turn considers only the 3 cards.
- The combat scene fades the hand out together; `CombatViewState` clears the shown hand on the event.
- Risk: a draw loop is now limited only by the deck size; balance sims watch it.
