---
type: Architecture Decision Record
title: Tempt hits the witch and a second target at half
description: Charm becomes Tempt (status Tempted) and Smitten becomes Craving; a Tempted enemy's action hits the witch and one random other enemy (itself when alone), every hit lowered by 50% and debuffs split at 50% rounded up, its block does nothing; supersedes the lone-enemy break.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T08:00:51Z
status: stable
lifecycle: accepted
deciders: []
---

# Tempt hits the witch and a second target at half

## Status

Accepted. Supersedes [charm-breaks-on-the-turn-of-a-lone-enemy](charm-breaks-on-the-turn-of-a-lone-enemy.md). Amends [dream-statuses-and-keywords-in-the-combat-engine](dream-statuses-and-keywords-in-the-combat-engine.md): a Tempted enemy no longer swaps its opponents and allies. Trello card #80 "Charm becomes Tempt, new rule".

## Context

The enemies are spirits controlled by the parasite. Tempting one reaches the real spirit inside (the witch lures it with something sweet) and the spirit rebels against the parasite. The old Charm turned an enemy's whole action against the other enemies and broke on a lone enemy, which made it useless against single enemies and bosses and gave the bots a "harmless" enemy. The owner replaced it with a rule that never cancels the attack on the witch.

## Decision

- Names: the ability is **Tempt**, the status on the enemy **Tempted** (`TemptStatus`, `data/statuses/tempted.tres`, id `tempted`, `TemptEffect`, `Combatant.is_tempted()`, `CardEffect.Counter.TEMPTED_ENEMY`, `Condition.ANY_TEMPTED`); Smitten is **Craving** (how badly the tempted spirit wants out: `CravingStatus`, `craving.tres`, `CravingEffect`). Enum int values are unchanged, so card files keep their meaning. Everything was renamed, including the Card Lab (build tag `tempt`, effect ids `tempt` / `craving`).
- A Tempted enemy's action (one action, as before: it expires at the end of its turn and does not stack) hits the witch AND one second target: another living enemy picked at random, or itself when it is alone. The witch is resolved first, then the second target.
- Every hit, on both targets, is lowered by 50%: one more factor at the end of `DamageCalc.hit`, multiplied with Weak, rounded down once: `(base + attack bonus + status flat [+ Craving when the target is not the witch]) x multiplier x Weak x 0.5`, floor. Per hit (a 5 + 5 is 2 + 2 on each target); a 1-damage hit becomes 0.
- Debuffs the action aims at the witch (Weak, Frail, Poison: `StatusEffect.is_debuff()`) land at 50%, rounded up, on the witch and on the second target. Its block does nothing (on itself or allies; `EFFECT_FAILED` "Tempted: no block"). Heal, shield, self buffs, spawns, spores, added cards and on-death effects work as usual on their usual targets. Poison on an enemy still never ticks.
- One pick per action (`EffectContext.tempt_target()`): every hit of a multi-hit and the debuff go to the same second target; if it dies mid-action the rest of the action picks again among the living others (itself if none). The pick uses its own seeded stream, `CombatEngine.tempt_rng`, copied by `clone()`, never `engine.rng`, so draws and shuffles do not change.
- A self-kill or ally-kill is a normal kill: on-death effects fire, bones are paid as for any kill, the fight is won when no enemy is left; no boss exception. A Tempted enemy that kills itself stops its action there, like an attacker killed by Recoil: what is left of the action (more hits, a debuff on the witch) never lands.
- The 50% numbers are the status's own tunables, `TemptStatus.hit_factor` and `debuff_factor` in `data/statuses/tempted.tres` (0.5 each), so the designer can soften or harden Tempt in the Inspector; player text says 50%.
- Craving is gained as Smitten was (cards give it to every Tempted enemy) and adds only to a Tempted enemy's hits on itself or other enemies, never on the witch.
- The intent shows what reaches the witch: halved damage (`intent_damage`, `intent_hit_damage`), Poison `ceil(n/2)`, block 0, with the note "Tempted: also hits another enemy" (or "also hits itself" when alone). `intended_attack` (Puppy Eyes, Pond Reflection) stays the enemy's full own attack. The bots' threat follows `intent_damage` / `intent_poison`.
- The rule is carried by `EffectContext.tempted`, set by the engine only for the enemy's action (not for its on-death effects); `opponents_of` / `allies_of` no longer look at the status.

## Consequences

- Tempt now matters against single enemies and the boss: a lone Tempted enemy hits itself for half its attack, and Craving adds to that. No card number changed; the owner retunes in the Card Lab (whose simplified combat copy follows the new rule).
- Bots and previews see real damage from a Tempted enemy; previews on clones need not show who is picked.
- Saves are unaffected (statuses are fight-local, card files keep their names).
