---
type: Architecture Decision Record
title: 'Combat engine: instant resolution, event log and replay model'
description: Node-free CombatEngine resolves everything instantly into a CombatEvent log; a played card resolves once as part of the whole-sequence replay; replay timing is a CombatSettings enum.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T13:28:38Z
status: stable
lifecycle: accepted
deciders: []
---

# Combat engine: instant resolution, event log and replay model

## Status

Accepted

## Context

SDD 7.3, 7.4, 7.6 and 11.1 describe a sequence that replays on every extension, enemy cards inside it, an action queue and "logic vs presentation". Several details were left open: does the card just played resolve once or twice, when do enemy cards replay, where do played cards go, what happens to a replay when an enemy dies.

## Decision

- `CombatEngine` (`features/combat/logic/`) is a node-free `RefCounted` that owns all fight state (witch and enemy `Combatant`s, piles, mana, `SequenceTracker`, `ActionQueue`) and exposes `play_card`, `sacrifice_card`, `end_turn`, `legal_actions`, `preview_play`, `get_intent`. Everything resolves instantly and appends `CombatEvent`s to `event_log`; scenes read them with `take_events()` and play them back. Logic never waits on presentation.
- A played card is paid, moved to the discard pile immediately, appended to the sequence (breaking it first when it does not fit; the original "strictly above the last PLAYER cost" rule is replaced by the combinations of `sequence-combinations-link-each-card-to-the-previous-one`) and then the WHOLE sequence replays in order. The new entry therefore resolves exactly once, as the last step of that replay (not once on play and again on replay).
- (Replaced by `turn-scoped-sequence-auto-end-turn-enemy-actions-outside`: enemy actions no longer join the sequence and the timing enum is gone.) Replay timing is one enum in `CombatSettings` (`data/combat/combat_settings.tres`): `PLAYER_ADDS_REPLAY` (default, SDD 7.4: an enemy card resolves once when added and replays only when the player extends) or `ALL_ADDS_REPLAY` (an enemy card also replays the whole sequence). Both are unit tested.
- Effects only talk to an `EffectContext` (target resolution by rule at resolution time, damage/block/heal/draw/Sugar/status primitives that record events). Damage passes the source's outgoing status hooks, the target's incoming hooks, then block. `OPPONENT_SECOND` falls back to the front enemy when only one is left. Statuses are templates (`StatusEffect` resources) copied onto the target; re-applying refreshes duration. Durations tick down at the start of the owner's turn.
- When an enemy dies (its entries leaving the sequence no longer applies, see the ADR above) the rest of that replay skips them; when the last enemy dies the remaining queue is dropped (WON); when the witch dies the fight is LOST immediately.
- `CombatEngine.clone()` copies runtime state so bots can look ahead.

## Consequences

The UI step only reads events and calls three methods, and the rules are testable headless. Because the played card goes to the discard pile before its effects resolve, a draw effect that empties the draw pile can reshuffle the card it came from. (Rally: see `turn-scoped-sequence-auto-end-turn-enemy-actions-outside`, it now lasts 2 turns and boosts the next enemy attacks.)
