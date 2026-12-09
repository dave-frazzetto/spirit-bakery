---
type: Product Requirements Document
title: Static mana pool
description: 'Third prototype simplification: a mana pool refilled every turn, flat 1-mana sacrifices, card costs +1, and a drag-over play preview.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-01T08:36:37Z
status: stable
lifecycle: approved
owner: []
decisions: [static-mana-pool-flat-sacrifice-and-play-preview-on-a-clone, turn-scoped-sequence-auto-end-turn-enemy-actions-outside]
---

# Static mana pool

## Status

Approved

## Problem

Playtests of the second prototype showed too much mental load: every turn started with 0 mana, every card had
its own sacrifice value, and the player had to work out which cards to burn before playing anything. On top of
that a drop on the sequence column replays the whole sequence, and the player could not see what that replay
would do before letting go of the card. Source: `SDDs/3_static_mana_pool`.

## Approach

Give the witch a fixed mana pool every turn, make sacrifices a flat top-up, raise every card cost by one so the
pool is not too generous, and preview the play while a card hovers over the sequence column. See the linked ADR
for how.

## Requirements

1. The player has a mana pool that is set to 3 at the start of every player turn (designer setting
   `CombatSettings.mana_per_turn`). Unspent mana is discarded at the end of the turn, never carried over.
2. In the combat scene the mana pool takes the place of the old sacrifice box (bottom right).
3. Cards have no sacrifice value any more.
4. Once sacrificing is unlocked (in the dungeon: Obi's Heart lit, ADR `substance-lights-the-familiar-stars`; never in
   the prologue, always in the Combat Test), any hand card can be sacrificed during the player turn; every card gives the same 1 mana
   (`CombatSettings.sacrifice_mana`) and goes to the discard pile. Sacrificed cards never enter the sequence.
5. Every card in `data/cards/` costs exactly 1 more mana than before. Nothing else is rebalanced.
6. The turn still ends by itself when no hand card can be paid for with the current mana plus sacrificing every
   other hand card (PRD `second-prototype-turn-flow`), now with flat sacrifice mana.
7. While a card is dragged over the sequence column the scene shows what playing it (and the replay of the whole
   sequence it triggers) would do: which enemies would die, how much damage each enemy would take, and the block
   or healing the witch would gain (small icons are fine). The preview never changes the real fight.

## Non-Goals

- Rebalancing enemies, encounters, rewards or card effects (prototype: balance pass deferred).
- Previewing the enemy turn or the draws a play would trigger.
- Changing the sequence combinations or the auto end turn rule beyond the new mana source.

## Success Metrics

- Unit tests cover the mana reset, the lost unspent mana, the flat sacrifice, the auto end turn with the new mana
  (`tests/unit/test_combat_turns.gd`) and the play preview (`tests/unit/test_combat_play_preview.gd`).
- The playthrough tests (`test_full_loop_*`, `test_no_soft_lock`) still reach the bakery.
- The combat balance sim runs without stuck fights.

## Open Questions

- Should the pool grow over a run (perks, relics) or stay fixed at 3?
- Should mana left at the end of a turn give anything back, now that it is predictable?
