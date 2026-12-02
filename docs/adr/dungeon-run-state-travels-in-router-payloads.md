---
type: Architecture Decision Record
title: Dungeon run state travels in router payloads
description: RunState (node-free) holds the deck copy, health and map progress and rides in SceneRouter payloads under KEY_RUN; map data and reward pool are Resources.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T13:26:57Z
status: deprecated
lifecycle: superseded
superseded_by: dungeonrun-host-owns-the-run-state-for-the-whole-run
deciders: []
---

# Dungeon run state travels in router payloads

## Status

Superseded by `dungeonrun-host-owns-the-run-state-for-the-whole-run` (the host scene owns the run; `RunState`, `RewardPool` and the node-free `RewardGenerator` stay).

## Context

The router frees the map scene on every switch (combat, perks), so map progress cannot live in the scene. The persistent deck must not change during a run (SDD 8.2).

## Decision

`RunState` (RefCounted) holds a copy of the deck, health, current/visited nodes and used perks. It rides in payloads under `KEY_RUN`; perk scenes return `{KEY_RUN: run}`. Merged cards are new CardData instances. Map (`DungeonMapData`/`MapNodeData`) and `RewardPool` are Resources in `data/dungeon/`. Rewards come from a seeded node-free `RewardGenerator`.

## Consequences

Run end just drops the object; GameState.deck is never written. The payload is untyped, so scenes cast it. Designers edit the map and pool in the Inspector.
