---
type: Architecture Decision Record
title: Identical enemies start their action loops one step apart
description: The k-th copy of an EnemyData in an encounter starts at action k (wrapping); a spawned copy starts at the number of living copies; phase two restarts at 0.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T15:35:22Z
status: stable
lifecycle: accepted
deciders: []
---

# Identical enemies start their action loops one step apart

## Status

Accepted

## Context

Every enemy started at action 0, so copies of one enemy attacked on the same turn and their hits stacked.

## Decision

The k-th copy (0-based, front to back, counted per `EnemyData` resource, not name) of an encounter starts at loop index k, wrapping (`Combatant.start_offset`, set in `CombatEngine.setup`). A spawned copy starts at the number of living copies of its type at that moment (a batch counts the copies just inserted). The first copy and lone enemies stay at 0; phase two restarts at 0 as before. No randomness; intents follow the stagger.

## Consequences

Pairs and groups no longer burst together, so early fights get easier: the combat and route sims must be re-run in the final balancing PR. A loop shorter than the number of copies still repeats offsets. Nothing is saved (fights are not persisted).
