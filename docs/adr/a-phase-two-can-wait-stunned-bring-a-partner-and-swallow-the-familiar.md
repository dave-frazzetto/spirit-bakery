---
type: Architecture Decision Record
title: A phase two can wait stunned, bring a partner and swallow the familiar
description: 'Two-phase fights are EnemyData fields and small engine rules: phase_two_waits stuns until the next enemy turn, phase_two_partner takes the front place and the aim, phase_two_swallows_familiar switches spending off while the partner lives'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-31T00:33:26Z
status: stable
lifecycle: accepted
deciders: []
---

# A phase two can wait stunned, bring a partner and swallow the familiar

## Status

Accepted

## Context

SDD 15 makes the final boss a fight in two phases: at half health it is stunned, then it swallows the familiar and opens
its eye, a second enemy. Until now phase two started in the middle of the hit that reached the threshold and only swapped
the action loop. The rules must hold for any familiar (Obi's Moonlight, the Oni's Fear) and any later boss.

## Decision

- The fight is data. `EnemyData.phase_two_waits`: at the threshold the enemy is stunned (no intent) and its next turn is
  only the change. `phase_two_partner`: an enemy that appears in the front place and takes the aim.
  `phase_two_swallows_familiar`: while the partner lives no spend gate pays. `EnemyActionData.only_with_partner`: the
  action is in the loop only while the partner lives.
- Whether the familiar is swallowed is never stored: it follows from a living enemy with a living partner.
- Swallowing switches off only the spend gates. The meter fills, Moon-phase links pay, stars work, and a gate already
  resolved never changes, so a spend card played unlit stays unlit after the partner's death.
- The partner's death shortens the loop; the other enemy's death takes the partner along, without its on-death effects.
- Three events are new: `STUNNED`, `FAMILIAR_SWALLOWED`, `FAMILIAR_FREED`.
- Bots count the partner's health before it appears, or they would avoid the threshold.

## Consequences

- A new two-phase enemy needs only `.tres` files. Phase twos without the new fields work as before.
- An enemy has at most one partner, and it always appears with phase two.
- Story beats of play (`sequence_linked`, `moonlight_spent`) are silent while the familiar is away, because he speaks in them.
- Bot fights may last 120 turns instead of 40, so sims of weak decks take longer.

Related: SDD 15, ADR `enemy-on-death-effects-resolve-inside-handle-death-before-the-win-check`.
