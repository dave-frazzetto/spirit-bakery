---
type: Architecture Decision Record
title: A card can make an enemy use its action on another enemy
description: 'Slumber Party''s effect UseIntentEffect makes the target use its next action at once on a random other enemy: only what was aimed at the witch happens, at full strength plus Craving, and the enemy keeps its own turn.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-27T16:44:29Z
status: stable
lifecycle: accepted
deciders: []
---

# A card can make an enemy use its action on another enemy

## Status

Accepted. Builds on [tempt-hits-the-witch-and-a-second-target-at-half](tempt-hits-the-witch-and-a-second-target-at-half.md), whose rule for the enemy's own turn does not change.

## Context

The owner changed Slumber Party to "Tempt the enemy. Spend 4: it uses its next action on a random enemy, once per card in the sequence". No effect could make an enemy act during the witch's turn: `MirrorIntentEffect` only turns the enemy's own attack number back on itself.

## Decision

- `UseIntentEffect` (`times_per`: the counter it repeats by) calls `EffectContext.use_intent(enemy)`, which resolves the enemy's next action with `EffectContext.redirected` set: every target rule that would pick the witch picks another living enemy at random instead, or the enemy itself when it is alone.
- Only the effects aimed at the witch happen (hits and debuffs). Block, heals, buffs, spawns, spores and added cards are skipped.
- Hits and debuffs land at full strength, not at Tempt's 50%. Craving adds to the hits while the enemy is Tempted.
- Each use picks again, from `CombatEngine.tempt_rng`, so draws and shuffles do not change.
- The action loop does not advance and Tempted stays: the enemy still takes its own turn.
- Slumber Party has no hexed version (owner decision); its file in `data/cards/hexed` is deleted.

## Consequences

- The paid effect fires on every replay of the card, with the sequence as long as it is then, like Jealous Spark.
- The play preview runs on a clone with the same random stream, so it shows the enemy that will be hit.
- The Card Lab knows the effect as `use_intent`; its copy of the fight takes the other enemies in turn instead of at random.
