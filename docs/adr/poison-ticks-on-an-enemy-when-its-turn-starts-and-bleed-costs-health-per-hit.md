---
type: Architecture Decision Record
title: Poison ticks on an enemy when its turn starts and Bleed costs health per hit
description: Poison on an enemy ticks at the start of its own turn, before it acts, and still ends with its turn; Bleed is a one-turn status that costs its stacks in health on every damage-effect hit, through block and Shield; both are status damage, not hits.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T13:20:36Z
status: stable
lifecycle: accepted
deciders: []
---

# Poison ticks on an enemy when its turn starts and Bleed costs health per hit

## Status

Accepted

## Context

The Nightmare build (PRD `nightmare-build`) puts Poison and a new Bleed status on enemies. Until now only the witch
ticked Poison (`_tick_end_of_turn`, ADR `weak-and-frail-share-one-percentstatus-poison-ticks-at-the-end-of-the-witch-s-turn-ignoring-block`),
and every status lasts until the end of its owner's turn (SDD 6 FR-7). The owner chose to keep that one-turn rule, to
tick an enemy's Poison when its turn starts, and to make Bleed cost health per hit taken.

## Decision

- An enemy ticks its status damage (`StatusEffect.end_of_turn_damage`, Poison) at the start of its own turn in
  `CombatEngine._enemy_act`, before it acts or skips the turn asleep. A death there skips its action. The witch still
  ticks at the end of her turn. Both go through one `_tick_status_damage`. Poison still expires with its owner's turn.
- Bleed is a `StatusEffect` with the hook `damage_per_hit_taken`. After every hit of a damage effect
  (`EffectContext.deal_damage`), the target loses that much health through `EffectContext.lose_health`, ignoring block
  and Shield, even when a shield charge ate the hit. Recoil's answer hits and status ticks are not damage-effect hits and
  do not make it bleed.
- Status damage (the Poison tick, Bleed, a burst) is never a hit: no Frail, bonuses, shield charge or Recoil. Its DAMAGE
  event has the combatant as its own source and carries the status, so the view names it.

## Consequences

- Poison an enemy gets on an enemy turn (a Tempted Hex Moth splitting its Poison) now ticks at the start of that
  enemy's next turn instead of doing nothing.
- Lethal Poison saves the witch the attack, which makes the payoff visible and stops it being a strictly worse
  damage.
- Bleed scales with the number of hits, so multi-hit cards, Sweep and the replayed sequence all feed it. Its
  `max_stacks` (6) keeps that growth in check.
- Card Lab and the combat view need no special case: a status's name and colour travel on the event.
