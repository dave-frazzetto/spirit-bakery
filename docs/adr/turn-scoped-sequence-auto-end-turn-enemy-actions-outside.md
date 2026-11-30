---
type: Architecture Decision Record
title: 'Turn-scoped sequence: auto end turn, clear at end of turn, enemy actions outside the sequence'
description: The sequence lives for one player turn (cleared at end of turn), enemy actions resolve once outside it, and the engine ends the turn by itself when no hand card can be paid for even by sacrificing the others.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T21:42:47Z
status: stable
lifecycle: accepted
deciders: []
---

# Turn-scoped sequence: auto end turn, clear at end of turn, enemy actions outside the sequence

## Status

Accepted

## Context

The second prototype SDD (`SDDs/2_second_prototype`, PRD `second-prototype-turn-flow`) asks for three combat changes:
the turn ends automatically when the player has no valid card left to play (with a UI element saying so), the
sequence clears at the end of the player's turn, and enemy attacks are no longer cards in the sequence, they just
resolve in the enemies' turn. Until now (`combat-engine-instant-resolution-event-log-and-replay-model`) the
sequence persisted across turns, enemy actions joined it as entries that replayed when the player extended it,
and `CombatSettings.timing` chose between two replay timings for those enemy entries.

Mana starts at 0 every turn and comes from sacrificing cards, so "no valid card" cannot mean "no affordable
card right now": at the start of almost every turn nothing is affordable yet.

## Decision

- **Valid card.** A hand card is playable this turn when its cost is covered by the current mana plus the
  sacrifice values of every OTHER hand card (`CombatEngine.has_playable_card()`). When no card passes, the only
  actions left are sacrifices, which are pointless because unused mana is lost at the end of the turn.
- **Auto end turn is a rule in the engine**, not in the scene, so bots, sims and tests see the same game.
  After every play and sacrifice, and at the start of every player turn, the engine checks the rule; when it
  fires it records `TURN_AUTO_ENDED` (with a reason) and runs the normal `end_turn()`. It is switchable in
  `CombatSettings.auto_end_turn` (on in `data/combat/combat_settings.tres`). The End Turn button still works
  at any time. Loop guard: a turn that ends by itself at its very start is skipped at most once per player
  action (a play, a sacrifice or the End Turn button; `idle_auto_ends`), so a deck that can never play cannot spin the fight on its own.
- **The sequence clears at the end of the player turn** (manual or automatic): `end_turn()` records
  `SEQUENCE_CLEARED` with the removed entries after `MANA_LOST`, before `ENEMY_TURN_STARTED`. Every turn starts
  a new sequence, so the first card of a turn always starts it.
- **Enemy actions are not sequence entries.** On its turn each enemy's action resolves once through the action
  queue (a transient `SequenceEntry` that never enters `SequenceTracker`) and is gone. Its `ACTIVATION` event
  carries `action` and `entry_index = -1`; the scene shows the move's name over the enemy instead of a sequence
  card. `CombatSettings.Timing`, `SequenceTracker.replays_on_add/remove_owner` and the `ENTRY_REMOVED` event
  are removed (nothing they described can happen any more).
- **UI signal.** The combat scene shows a "TURN OVER / No playable cards" notice over the battlefield and
  pulses the End Turn button, for `turn_notice_beats` beats, before the enemy turn plays back.
- **Bots** (`CombatBot`, `CombatPlanner`, scene drivers in tests) stop as soon as the turn they were playing is
  no longer current (`CombatBot.same_turn`), so they never end an extra turn after an automatic one. The
  planner's weights for sequence entries left at the end of a turn are removed (the sequence is always empty then).
- **Rally lasts 2 turns** (`data/statuses/damage_up_rally.tres`). Statuses tick at the start of their owner's
  turn, before it acts; with duration 1 Rally only ever boosted enemy entries replayed during the player turn,
  which no longer exist, so it would do nothing. With 2 it boosts the allies' next attacks (the option the
  balance ADR named for a designer who wants a stronger Moth).

## Consequences

- Fights are a little easier and longer: enemy attacks no longer repeat during the player's turn, and the
  player's sequence no longer carries over to the next turn. Sims on 2026-11-30 (starter deck vs abyss trio,
  enemy numbers of commit `0d23be3`), main then this change: strong bot 100% / 100% fights, median 2 / 3 turns,
  36.6 / 39.0 health left; greedy bot 84.0% / 94.5%, median 4 / 6 turns; strong bot runs 100% / 100%,
  final health 36.8 / 39.0. Balance stays deliberately easy (pass deferred).
- A play or sacrifice can now return with the enemy turn and the next player turn already resolved; callers
  that end turns themselves must check `engine.turn` first (`CombatBot.same_turn`). The scene's event playback
  handles it in one batch.
- `CombatTestKit.engine()` switches auto end turn off (rules tests set hands by hand and empty them on purpose);
  `CombatTestKit.auto_end()` switches it back on for the tests of this rule.
- Supersedes the enemy-entry, replay-timing and "dead enemy's entries vanish" parts of
  `combat-engine-instant-resolution-event-log-and-replay-model`, and the Rally duration of
  `combat-and-run-balance-strong-search-bot-sdd-closer-enemy-numbers`.
