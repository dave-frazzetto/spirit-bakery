---
type: Architecture Decision Record
title: Enemy on-death effects resolve inside handle_death before the win check
description: EnemyData.on_death_effects resolve right after ENEMY_DIED with the dead enemy as source; SpawnEnemiesEffect inserts at the dead enemy's index and is capped by CombatSettings.max_living_enemies; spawns give no bones
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-13T14:31:11Z
status: stable
lifecycle: accepted
deciders: []
---

# Enemy on-death effects resolve inside handle_death before the win check

## Status

Accepted

## Context

SDD `6_dreams_card_pool` FR-32 and PRD `dreams-card-pool` slice 3: some enemies must do something when they die (split, burst). The effect has to fire for every kind of death (a card hit, Eclipse halving, a sweep kill), before the fight can be declared won, so a split keeps the fight going.

## Decision

- `EnemyData.on_death_effects` (an `Array[CardEffect]`) resolve inside `CombatEngine.handle_death`, right after `ENEMY_DIED`: it records `ON_DEATH_TRIGGERED`, then applies each effect through an `EffectContext` whose source is the dead enemy (`OPPONENT_FRONT` rule). The win check comes after, and only when no enemy is left.
- `SpawnEnemiesEffect` inserts new enemies at the dead enemy's index (or right behind a living spawner) through `CombatEngine.spawn_enemies`, recording `ENEMY_SPAWNED` and `INTENT_CHANGED`. `CombatSettings.max_living_enemies` (4) caps the living enemies; spawns that do not fit record one `EFFECT_FAILED`.
- Spawns never join `encounter.enemies`; bones count that list, so spawned enemies give no bones.
- Recursion (an on-death kill that triggers another) is bounded by `MAX_DEATH_DEPTH`; an enemy must never spawn its own type (tested: the spawn graph is acyclic).
- Presentation: the combat view state snapshots spawned enemies fresh; `CombatStage.add_enemy_actor` lets the dungeon overlay build a world actor for a spawn (`WorldCombatStage`, freed by `RoomWorld.finish_fight`).
- `Combatant.clone()` copies `spawned`, so look-ahead and the drag preview (`PlayOutcomePreview.spawned`) see splits.

## Consequences

- Splits and bursts work for every kill path with one rule and one place. The engine keeps one end-of-fight check.
- The preview, planner and view state had to learn about enemies that appear mid-fight.
- Spawns are not rewarded, so a split enemy is not a bone farm.

Related: PRD `dreams-card-pool`.
