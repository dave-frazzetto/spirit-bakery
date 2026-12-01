---
type: Architecture Decision Record
title: Static mana pool per turn, flat sacrifice mana, play preview on a clone
description: Mana refills to CombatSettings.mana_per_turn each turn, every sacrifice gives CombatSettings.sacrifice_mana, CardData loses sacrifice_value, and the drag-over preview runs the play on an engine clone.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-01T08:36:37Z
status: stable
lifecycle: accepted
deciders: []
---

# Static mana pool per turn, flat sacrifice mana, play preview on a clone

## Status

Accepted

## Context

PRD `static-mana-pool` (SDD `SDDs/3_static_mana_pool`) replaces the "mana only from sacrifices" model: until now
mana started at 0 every turn and each card carried its own `CardData.sacrifice_value`. The PRD asks for a pool
of 3 per turn, a flat 1 mana per sacrifice, every card cost +1, and a drag-over preview of what a play and its
sequence replay would do. The engine resolves everything instantly and records events
(`combat-engine-instant-resolution-event-log-and-replay-model`); the scene only plays them back.

## Decision

- **Mana per turn is a setting.** `CombatSettings.mana_per_turn` (3 in `data/combat/combat_settings.tres`). At the
  start of every player turn the engine sets `mana` to it and records `MANA_CHANGED` right after
  `PLAYER_TURN_STARTED` (before `BLOCK_CLEARED`, status ticks and `CARDS_DRAWN`), so the view refills the pool
  first. The end of turn is unchanged: `MANA_LOST` with the unspent amount, then `MANA_CHANGED` 0.
- **Flat sacrifice mana.** `CardData.sacrifice_value` is removed. `sacrifice_card` gives
  `CombatSettings.sacrifice_mana` (1) for any card, records it in `CARD_SACRIFICED.amount`, and moves the card to
  the discard pile. Sacrificing stays allowed for any hand card on the player turn (the player decides; it is
  pointless only when no card becomes payable, which is what the auto end rule checks).
- **Auto end turn** (`turn-scoped-sequence-auto-end-turn-enemy-actions-outside`) keeps its meaning: a card is
  playable when `cost <= mana + sacrifice_mana * (hand size - 1)`.
- **Card costs +1** are data only (`data/cards/*.tres`); `CardData.cost` export range widened to 0..9. The cauldron
  merge now takes only the cost from the cost card.
- **Play preview on a clone.** `CombatEngine.preview_play_outcome(hand_index) -> PlayOutcomePreview` (null when the
  card cannot be played) plays the card on `clone()` with a duplicated settings copy that has auto end turn off,
  so the preview stops at the end of the play (no enemy turn). `PlayOutcomePreview`
  (`features/combat/logic/play_outcome_preview.gd`) sums the clone's events: per living enemy (pointing at the real
  `Combatant`) health and block lost, block gained, health/block after and `dies`; for the witch block gained,
  healing, self-damage (health and block lost), Sugar gained/spent and health/block after; plus `fight_won` /
  `fight_lost` and `extends_sequence`. The clone has its own RNG copy and event log, so the real engine's state,
  events and RNG are untouched, and the preview matches what the real play will do.

## Consequences

- Turns open with something to play, and the first decision is "what to play", not "what to burn".
- Designers tune the pool and the sacrifice top-up in one resource; cards lose one field to balance.
- Card balance shifts (more mana early, costs +1): the sims and playthrough seeds are re-checked, enemies are
  deliberately not retuned (prototype).
- The preview costs one engine clone per hovered card, which is cheap (the bots clone hundreds per turn).
- A preview of a play that draws cards uses the real draw order on the clone, but only damage, block, healing and
  deaths are reported, so it reveals nothing about the draw pile.
