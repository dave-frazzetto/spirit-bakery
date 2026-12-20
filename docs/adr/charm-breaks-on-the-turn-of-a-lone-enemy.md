---
type: Architecture Decision Record
title: Charm breaks on the turn of a lone enemy
description: A charmed enemy with no other enemy left when its turn comes breaks free and attacks the witch; charming a lone enemy is still allowed and paid for. Smitten adds damage to a charmed enemy's hits on others.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-17T15:17:26Z
status: deprecated
lifecycle: superseded
superseded_by: tempt-hits-the-witch-and-a-second-target-at-half
deciders: []
---

# Charm breaks on the turn of a lone enemy

## Status

Superseded by [tempt-hits-the-witch-and-a-second-target-at-half](tempt-hits-the-witch-and-a-second-target-at-half.md) (Charm is now Tempt, Smitten is Craving). Was accepted. Amends [dream-statuses-and-keywords-in-the-combat-engine](dream-statuses-and-keywords-in-the-combat-engine.md): a lone charmed enemy no longer hits itself.

## Context

The Charm build (PRD `card-archetypes`) makes enemies hurt each other and should be weak against a single enemy. With the old rule a lone enemy hit itself for its full damage, so the build was strongest exactly where it should be weakest, and an enemy charmed every turn could never attack.

## Decision

- Owner's rule: a lone enemy can be charmed and the Moonlight is spent. When its turn comes and no other enemy is alive, the Charm breaks (`STATUS_EXPIRED`, text "Charm breaks") and it attacks the witch.
- `CombatEngine.fights_for_witch(enemy)` is the one check (charmed and not alone) behind the turn, the intent numbers and the bots' threat.
- If a charmed enemy's own action defeats the last other enemy, the rest of that action hits nobody.
- Smitten is a debuff that only charmed enemies gain: their hits on other enemies deal the stacks more. It ends with the enemy's turn, like Charm.

## Consequences

- Against the boss the Charm cards are fillers; Pond Reflection is the build's answer to a single enemy.
- An enemy may be charmed two turns in a row.
