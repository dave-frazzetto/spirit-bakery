---
type: Architecture Decision Record
title: Shield charges are combatant state spent per hit in deal_damage
description: 'Each deal_damage call is one hit: a shielded enemy spends one charge and takes 0, with SHIELD_CHANGED instead of DAMAGE; halving and Poison bypass; charges persist and are in the planner key and preview'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-13T14:31:11Z
status: stable
lifecycle: accepted
deciders: []
---

# Shield charges are combatant state spent per hit in deal_damage

## Status

Accepted

## Context

SDD `6_dreams_card_pool` FR-32 and PRD `dreams-card-pool` slice 3: the Shielded archetype punishes one big hit. Several hits (a sequence replay, a Sweep) must each matter, and the numbers shown to the player and the bots must agree with the engine.

## Decision

- `Combatant.shield_charges` (copied from `EnemyData.shield_charges`, added by `GainShieldEffect`) is state, not a status: it does not expire.
- Every `EffectContext.deal_damage` call is one hit, even a 0-damage one, and a Sweep is one hit per enemy. A target with charges loses one and the hit stops there: `SHIELD_CHANGED` ("spent") replaces `DAMAGE`; block, death and phase checks are untouched.
- Eclipse halving (`lose_health`) and the Poison tick bypass shields. Charges persist across turns.
- `clone()`, the planner state key (`s<charges>`), the planner score (`w_shield_hp`), the bot score (`weight_enemy_shield`), `PlayOutcomePreview` (`shields_spent`, `shields_after`) and the view state mirror them.

## Consequences

- Multi-hit plays (replays, Echo, Sweep) strip shields quickly, which is the intended counter.
- Every new effect that damages must go through `deal_damage` to respect shields.
- The weights are slice 4 placeholders.

Related: PRD `dreams-card-pool`.
