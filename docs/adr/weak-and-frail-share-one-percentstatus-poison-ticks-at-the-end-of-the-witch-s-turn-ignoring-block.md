---
type: Architecture Decision Record
title: Weak and Frail share one PercentStatus; Poison ticks at the end of the witch's turn ignoring block
description: One PercentStatus script for Weak and Frail (a stat setting), StatusEffect hooks block_factor and end_of_turn_damage, DamageCalc.block_gain reads Frail from the gainer, Poison ticks through block before expiry
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-13T14:31:11Z
status: stable
lifecycle: accepted
deciders: []
---

# Weak and Frail share one PercentStatus; Poison ticks at the end of the witch's turn ignoring block

## Status

Accepted. The Weak / Frail split is superseded by `frail-cuts-damage-and-block-together-weak-is-merged-into-it`; Poison's end-of-turn tick still stands.

## Context

SDD `6_dreams_card_pool` FR-20 and FR-32: Weak (-X% damage) already existed as its own script; Frail (-10% block per stack) is the same shape on another stat, and Poison deals its stacks at a different moment than any hit.

## Decision

- One script, `PercentStatus`, serves Weak and Frail: `stat` (DAMAGE_DEALT or BLOCK_GAINED) picks `damage_factor()` or `block_factor()`; `data/statuses/weak.tres` and `frail.tres` are two data files.
- `StatusEffect` gains two hooks: `block_factor()` (1.0) and `end_of_turn_damage()` (0). `DamageCalc.block_gain` multiplies the gainer's factors and rounds down; `EffectContext.gain_block` records nothing when no block is left.
- `PoisonStatus.end_of_turn_damage()` returns its stacks. `CombatEngine._end_turn` ticks it on the witch before her statuses expire: health is lost directly (block ignored), recorded as a `DAMAGE` with source = target = the witch and `status` set. Only the witch ticks. Poison then expires under the one-turn rule, so damage-over-time enemies re-apply it.
- The forecast reads the same code: `intent_block` (Frail-aware), `intent_poison` and `action_poison` (also used by the planner).

## Consequences

- A new percent status is one `.tres`, no code.
- Poison cannot be blocked, so protection cards do not answer it; the answer is killing the source.
- Enemies do not tick Poison yet (only the witch has it).

Related: PRD `dreams-card-pool`.
