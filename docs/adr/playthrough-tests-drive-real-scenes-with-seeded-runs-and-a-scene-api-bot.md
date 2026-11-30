---
type: Architecture Decision Record
title: Playthrough tests drive real scenes with seeded runs and a scene-API bot
description: 'Stage 5 integration tests play whole runs through the real scenes: the dungeon seeds each fight from the run RNG, tests reseed the run, and the greedy CombatBot plans are executed through the combat scene test API in instant mode.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T14:28:44Z
status: stable
lifecycle: accepted
deciders: []
---

# Playthrough tests drive real scenes with seeded runs and a scene-API bot

## Status

Accepted

## Context

SDD 11.5 requires automated full playthroughs. The door starts an unseeded dungeon run and combat requests used a random shuffle seed, so a fight outcome was not reproducible. Forcing results with `finish(won)` would skip the combat scene and prove nothing about the loop. The combat balance pass is deferred, so the greedy bot wins only with some seeds.

## Decision

- `DungeonMap` seeds every `CombatRequest` from the run's RNG (`request.rng_seed = run.rng.randi()`); a seeded run replays the same fights.
- Tests reseed the run right after the map opens (`PlaythroughTest.enter_dungeon`) and use a documented `WINNING_SEED` that wins every path of the real map with the starter deck.
- Fights are played by `CombatBot.next_plan` (public, greedy policy) executed through the combat scene test API (`play_hand_card`, `sacrifice_hand_card`, `end_turn`) in instant mode. A random-policy variant feeds the no-soft-lock test. Results are never forced.
- Shared helpers live in `tests/support/playthrough_test.gd` (extends `RoutedTest`).

## Consequences

- Positive: whole loops (menu, intro, bakery, map, perks, fights, craft, defeat) are verified headless against the real scenes.
- Negative: the winning seed depends on balance and the starter deck; after the balance pass it may need re-picking (the tests say where).
- Neutral: the playthrough tests add about 40 s to the suite.
