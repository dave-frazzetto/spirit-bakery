---
type: Architecture Decision Record
title: DungeonRun host owns the run state for the whole run
description: The dungeon scene DungeonRun owns RunState and swaps rooms inside itself; no per-room routing, per-node drops removed; ingredients and substance reach GameState when gathered.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T11:44:52Z
status: stable
lifecycle: accepted
deciders: []
---

# DungeonRun host owns the run state for the whole run

## Status

Accepted

## Context

`dungeon-run-state-travels-in-router-payloads` carried `RunState` through router payloads because every map node, perk and fight was a separate scene switch. With the explorable abyss the player walks rooms continuously, perks and combat are overlays, and no scene is freed between rooms, so there is nothing to carry the state across.

## Decision

- `DungeonRun` (`features/dungeon/run/dungeon_run.tscn`, scene id `dungeon`) is the only dungeon scene the router knows. It owns the `RunState` for the whole run (created in the host, or taken from `SceneRouter.KEY_RUN` if a test passes one) and swaps rooms inside itself: a door enters the next node and loads its room. The router ids `dungeon_map`, `campfire`, `cauldron`, `altar` are removed; `combat` stays for standalone use and for the overlay.
- The host is a small state machine (EXPLORING, FIGHT_INTRO, COMBAT, REWARD, PERK, MAP, DIALOGUE, SUMMARY, ENDED) with a test API (`get_run`, `get_world`, `get_combat_overlay`, `get_state`, `toggle_overview`, `open_perk`, ...). The run ends once through `RunState.finish`, which emits `EventBus.run_ended`, for victory, defeat and abandon, then goes to the bakery.
- `RunState` is still node-free and holds the deck copy, health, current and visited nodes and used perks. Ingredients and substance go to `GameState` the moment they are gathered or won, so defeat keeps them; the deck and health are dropped with the run.
- `MapNodeData.drops` and `encounter` are removed: ingredients come from gathering spots and encounters from the room layouts plus the node's override arrays (see `dungeon-rooms-as-3d-scenes-with-billboard-placeholders`). `PerkScene` no longer routes; it emits `finished` and the host frees it.

## Consequences

This supersedes `dungeon-run-state-travels-in-router-payloads`. `dungeon-maps-as-layout-scenes` stays valid for authoring and conversion of the map (`DungeonLayout`, `MapMarker`, computed levels); only its `encounter` and `drops` fields and `DungeonMap` as the runtime scene are gone, and the map is now shown read-only as an overview. Playthrough tests drive `DungeonRun` through its test API instead of router scenes. Per-node drop rules and the plain-bun guarantee tests were replaced by the entry-room gathering guarantee.
