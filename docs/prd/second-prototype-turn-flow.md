---
type: Product Requirements Document
title: Second prototype turn flow
description: 'Second prototype: turns end by themselves when nothing is playable, the sequence clears at end of turn, enemy actions are not sequence cards.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T21:42:47Z
status: stable
lifecycle: approved
owner: []
decisions: [turn-scoped-sequence-auto-end-turn-enemy-actions-outside, sequence-combinations-link-each-card-to-the-previous-one]
---

# Second prototype turn flow

## Status

Approved

## Problem

In the first prototype the sequence persisted across turns and enemy attacks were cards inside it that replayed
whenever the player extended it, which made a turn hard to read: the player's chain mixed with enemy moves and
the player could not tell what their own play would trigger. Turns also only ended on the End Turn button, even
when nothing could be played any more. Source: `SDDs/2_second_prototype`.

## Approach

Make the sequence belong to one player turn, take enemy attacks out of it, and end the turn by itself when
nothing is playable. See the linked ADR for how.

## Requirements

1. When the player has no valid card left in hand, the turn ends automatically. A card is valid when its cost can
   be paid with the current mana plus sacrificing the other hand cards (an empty hand has no valid card).
2. A UI element signals that the turn ended by itself (a "TURN OVER" notice and a pulse on End Turn).
3. The sequence clears at the end of the player's turn, however the turn ended.
4. Enemy attacks and other enemy actions are not cards in the sequence: each resolves once in the enemy's turn,
   never replays, and never appears in the sequence column.
5. The End Turn button keeps working at any time. A designer can switch the automatic end off in
   `data/combat/combat_settings.tres`.

## Non-Goals

- Balance retuning (deliberately easy for now; the balance pass is deferred), apart from Rally, which would
  otherwise do nothing.
- New card or enemy content, and new art for the notice.
- Asking the player to confirm before an automatic end.

## Success Metrics

- Unit tests cover each requirement (`tests/unit/test_combat_turns.gd`, `test_combat_sequence.gd`) and the
  playthrough tests (`test_full_loop_*`, `test_no_soft_lock`) still reach the bakery.
- No soft lock: a fight never waits on a turn that has no playable card, and never loops on its own.

## Open Questions

- Should the notice also name the reason in more detail (for example the cheapest card's cost)?
