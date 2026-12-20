---
type: Architecture Decision Record
title: Dream statuses and keywords in the combat engine
description: Sleep and Charm are StatusEffect subclasses the engine reads, Awakening lives in EffectContext.deal_damage, Once/Afterimage are CardEffect.timing, Wildcard is a SequenceTracker combination, Echo uses CombatEngine.resolve_again, and enemy traits and phase two are EnemyData fields.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T19:25:04Z
status: stable
lifecycle: accepted
deciders: []
---

# Dream statuses and keywords in the combat engine

## Status

Amended by [statuses-last-until-the-end-of-their-owner-s-turn-and-stack](statuses-last-until-the-end-of-their-owner-s-turn-and-stack.md): durations, wake status and permanent statuses are gone; Sleep and Charm are dormant (no card uses them).

Amended by [tempt-hits-the-witch-and-a-second-target-at-half](tempt-hits-the-witch-and-a-second-target-at-half.md): Charm is now Tempt (status Tempted, `TemptStatus`) and no longer flips `opponents_of` / `allies_of`; a Tempted enemy hits the witch and a second target at half.


Accepted

## Context

PRD `dream-deck` adds the dream schools (Lullaby: Sleep and Awakening; Sleepwalk: Charm; Lucid: Wildcard, Echo,
Once / Afterimage), enemy traits and a two-phase boss. The engine is node-free and resolves instantly into an event
log (`combat-engine-instant-resolution-event-log-and-replay-model`); effects are `CardEffect` resources
(`effect-library-resources`). The new rules should fit those models, stay designer-tunable and keep one engine
for the scene, the bots and the sims.

## Decision

- **Sleep and Charm are `StatusEffect` subclasses** (`SleepStatus`, `CharmStatus`; `data/statuses/sleep.tres`,
  `charm.tres`, duration 1) that the engine reads through `Combatant.is_asleep()` / `is_charmed()`. A sleeping enemy
  skips its turn (`TURN_SKIPPED`, its intent stays). Re-applying refreshes the duration (`StatusEffect.merge`),
  never stacks. Immunity is `EnemyData.immune_to`, `phase_two_immune_to` or an `ImmunityStatus`
  (`restless.tres`); an immune target records `EFFECT_FAILED`.
- **Awakening lives in `EffectContext.deal_damage`**: a hit on a sleeping target wakes it (`WOKEN`, then the Sleep's
  `STATUS_EXPIRED`) and adds `DamageEffect.awakening_bonus` (the card's Rude Awakening ability; superseded 2026-12-03:
  the global `CombatSettings.wake_bonus` was removed, a plain hit only wakes) to that hit; the
  target then gets its `EnemyData.wake_status`. `WakeEffect` wakes without a hit (bonus 0).
- **Charm flips `opponents_of` / `allies_of`** for a charmed enemy: opponents = the other living enemies (itself when
  alone), allies = itself only (its support never reaches the witch; cards it would add to her deck scatter). The
  witch's targeting is unchanged.
- **Enemy statuses tick after the enemy acts**, so duration N covers its next N turns (a status an enemy gives
  itself during its own action is not ticked that turn); the witch's still tick at her turn start. Rally (`damage_up_rally.tres`) went from 2 to 1 to keep its old behaviour. `StatusEffect.permanent`
  never ticks (Swell, a stacking `DamageUpStatus`).
- **Once / Afterimage are `CardEffect.timing`** (ALWAYS / ONCE / AFTERIMAGE), checked with `happens(replay)` where
  the queue applies an effect; `rules_text()` adds the "Once: " / "Afterimage: " prefix.
- **Wildcard is a `SequenceTracker.Combination`** (WILDCARD, `CombatSettings.allow_wildcard`): it links when the new
  card or the previous player card has `CardData.wildcard`.
- **Echo uses `CombatEngine.resolve_again(entry, depth)`**: the entry resolves again as a replay (Once quiet,
  Afterimage fires); the depth guards Echo chains.
- **Counters** (`CardEffect.Counter`: sequence card, sleeping enemy, charmed enemy) give `DamageEffect` /
  `BlockEffect` a `bonus_per` / `bonus_amount`, counted by `EffectContext.count`.
- **Enemy traits and phase two are `EnemyData` fields**: `traits_text`, `immune_to`, `block_per_card_resolved`
  (block every time a player card resolves, replays and echoes included), `wake_status`, `phase_two_at`,
  `phase_two_name`, `phase_two_actions`, `phase_two_immune_to`, `phase_two_cleanses`. Phase two starts from
  `deal_damage` (`PHASE_CHANGED`, cleansed statuses expire, `INTENT_CHANGED`).
- New effects: `ApplyStatusEffect` duration override, `DrawEffect`, `HealEffect`, `EchoEffect`, `GainManaEffect`,
  `MirrorIntentEffect`, `AddCardsEffect` (`CARDS_ADDED`, fight-only copies into the draw or discard pile),
  `WakeEffect`; new target rule `Targeting.Rule.ALLY_FRONT` (appended). All are importer keys
  (`addons/card_importer`).

Rejected alternatives:

- **Stacking Sleep**: replays would lock an enemy for many turns; refresh-only keeps one skipped turn per chain.
- **Charm as a bodyguard** (the charmed enemy shields or fights beside the witch): too strong and harder to read;
  charm only retargets.
- **Summons for the boss**: new spawn rules and line-up work in the overlay; the Brood Queen lays Spore cards instead.
- **A separate keyword system**: statuses, effect timing and settings already cover every keyword with the existing
  resources and events.

## Consequences

- Designers add dream content with `.tres` files only (statuses, enemies with traits, cards with timing and
  counters) and tune each card's Rude Awakening bonus (`awakening_bonus`).
- The scene shows the new events (`WOKEN`, `TURN_SKIPPED`, `PHASE_CHANGED`, `CARDS_ADDED`, `EFFECT_FAILED`) and the
  enemy traits text; `intent_damage` is 0 for a sleeping or charmed enemy.
- Statuses with a duration on enemies changed meaning (they now cover the next N enemy turns), so enemy status data
  was checked and Rally adjusted.
- Bots and the play preview get the rules for free (they run the same engine on clones).
