---
type: Architecture Decision Record
title: Card effects carry one condition with an optional better number
description: 'CardEffect gains when, value and instead: an effect waits for one condition, or always happens and swaps its number while the condition holds; one rule reads the same facts for the engine and the live card text.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-17T15:17:26Z
status: stable
lifecycle: accepted
deciders: []
---

# Card effects carry one condition with an optional better number

## Status

Accepted. Extends [effect-library-resources](effect-library-resources.md).

## Context

Eight planned cards (PRD `card-archetypes`) depend on the state of the fight: "Gain 1 Moonlight. With 5+ block, gain 3 instead", "If it defeats an enemy, gain 3 Moonlight". One effect script per card would repeat the same check, and the card text in the hand would need each rule a second time.

## Decision

- `CardEffect` has `when` (`CardEffect.Condition`), `value` and `instead`. Every effect can wait for a condition. Damage, block, Moonlight and Recoil can also swap their number: with `instead` above 0 the effect always happens and the condition only picks the number.
- `CardEffect.condition_met(info)` is the one rule. The engine passes `EffectContext.facts()` while the card resolves and the hand passes `CombatEngine.live_info()`, so the text and the result cannot disagree. A missing fact never holds, so a card outside a fight shows both numbers.
- Conditions are read when the effect resolves, again on every replay. A `KILLED` condition sees only kills of that resolution.
- A spend gate does not pay when none of its paid effects would change anything (`worth_paying`): a Charm on enemies that are all charmed, Smitten with nobody charmed, Pillow Avalanche without block, Pond Reflection on an enemy that does not attack, Full Moon with nothing to replay.
- A merged card writes one block of text per source card, in the order they resolve, because the first card can now change what the second one reads.
- The hand lights a spend clause by the same rule: `CombatEngine.live_info` lists the gates that would change nothing (`idle_gates`).

## Consequences

- A conditional card is data, with no new script, in the importer and in the Card Lab (`when=`, `value=`, `instead=`).
- One condition per effect. A card with two opposite branches (Puppy Eyes) lists two effects with opposite conditions.
- Alternative rejected: a wrapper effect holding a list of effects. It hides the inner effects from the card text, the spend gate, the cauldron merge and the importer.
