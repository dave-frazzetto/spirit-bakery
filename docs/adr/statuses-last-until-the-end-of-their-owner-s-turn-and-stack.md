---
type: Architecture Decision Record
title: Statuses last until the end of their owner's turn and stack
description: A status is a stack count on one StatusEffect that expires at the end of its owner's turn; Swell is an attack-bonus trait, Restless is immune_to, Sequence Might is a witch passive and Weak is a percent status (SDD 6 FR-7, FR-8, FR-20).
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-13T12:49:16Z
status: stable
lifecycle: accepted
deciders: []
---

# Statuses last until the end of their owner's turn and stack

## Status

Accepted

## Context

Sleep, Charm and Rally lasted a number of turns with per-status tick rules, Swell and Restless were statuses, and Sequence Might was a permanent status on the witch. The Dreams pool (PRD `dreams-card-pool`, SDD `SDDs/6_dreams_card_pool.md`, FR-7, FR-8, FR-20) needs statuses that are cheap to read: one rule for every status, and numbers that stack.

## Decision

- A status is one `StatusEffect` with an `@export_storage stacks` count (`shows_stacks` decides whether the badge prints it). Re-applying a status with the same id adds stacks (`merge`); `duration`, `permanent` and the tick events are gone.
- A status expires at the end of its OWNER's turn: the current turn when gained during it, otherwise the owner's next turn. The witch's statuses expire in `_end_turn` right after `SEQUENCE_CLEARED`; an enemy's at the end of its `_enemy_act`, also after a skipped (asleep) turn. `Combatant.expire_statuses()` records `STATUS_EXPIRED`; changes record `STATUS_APPLIED` / `STATUS_CHANGED` with the stack count.
- Hooks are `flat_damage_bonus()` (Rally: `bonus` x stacks), `damage_factor()` (Weak: minus `percent_per_stack` % per stack, `PercentStatus` with stat DAMAGE_DEALT, `data/statuses/weak.tres`; the same script with stat BLOCK_GAINED is Frail, `block_factor()`, `data/statuses/frail.tres`) and `modify_incoming_damage()`.
- Swell is no status: it is `Combatant.attack_bonus`, a permanent trait raised by `GainAttackBonusEffect` (`ATTACK_BONUS_CHANGED`) for the rest of the fight. Restless is no status: it is `EnemyData.immune_to`. Sequence Might is the witch passive `WitchPassives.sequence_damage` read through `engine.sequence_multiplier()`; `ImmunityStatus` and `SequenceMightStatus` are deleted.
- Sleep and Charm keep their code and tests (dormant: no card applies them).

## Consequences

- One expiry rule instead of per-status tick logic; stacking makes Weak and Rally scale with repeated applications.
- `Combatant.is_immune` reads only `EnemyData`; the combat view shows trait lines for the attack bonus and the passive.
- Amends [dream-statuses-and-keywords-in-the-combat-engine](dream-statuses-and-keywords-in-the-combat-engine.md): its duration and wake-status rules no longer apply.
- Alternative rejected: keeping `duration` and adding stacks on top, which leaves two ways for a status to end.
