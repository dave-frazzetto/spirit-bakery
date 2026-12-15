---
type: Architecture Decision Record
title: Dungeon resume is room-level and fights restart from turn 1
description: A dungeon save restores the run at room level; a fight in progress restarts from turn 1 with the HP it started with (implemented in PR 2).
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-15T15:49:50Z
status: stable
lifecycle: accepted
deciders: []
---

# Dungeon resume is room-level and fights restart from turn 1

## Status

Accepted. Implemented in slice 2 (slice 1 continues a dungeon save in the bakery with the run abandoned).

## Context

A dungeon run holds a lot of live state (deck copy, HP, bones, Obi level, visited nodes, perks used, wells fed,
shop stock, rng, gathering spots) and a fight holds far more (hands, piles, statuses, enemy intents). Saving a fight
mid-turn would couple the save to the whole combat engine.

## Decision

A run saves its `RunState` at room level: deck, HP, max HP, bones and Obi level, current node, visited nodes, used
perks, gains, wells fed, shop stocks and removals, rng state and gather spots. A quit during a fight restarts that
fight on Continue from turn 1 with the HP it started with and the same seed. An Obi level-up offer not yet picked
comes back on Continue.

## Consequences

The save stays small and the combat engine knows nothing about saving. A player quitting mid-fight redoes that fight.
