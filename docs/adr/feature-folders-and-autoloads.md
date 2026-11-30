---
type: Architecture Decision Record
title: Feature folders and thin autoloads
description: Organise by feature (core/, features/, data/); four thin autoloads (EventBus, GameState, SceneRouter, DialogueManager) are the only cross-feature channels.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T13:02:08Z
status: stable
lifecycle: accepted
deciders: []
---

# Feature folders and thin autoloads

## Status

Accepted

## Context

Several developers (combat, dungeon, bakery) work in parallel on the prototype (SDD 10). Godot scenes conflict easily, and the SDD requires that features never load each other's scenes or call each other's scripts.

## Decision

- The repository is organised by feature: `core/` (autoloads, shared UI, base data types), `features/<feature>/`, `data/` (designer `.tres` content), `tests/`, `docs/`.
- Features talk only through four autoloads, each thin and documented:
  - `EventBus` (`core/autoload/event_bus.gd`): global past-tense signals, no state.
  - `GameState` (`core/autoload/game_state.gd`): persistent plain data (day, gold, ingredients, crafted goods, deck, max health, familiars, flags); no rules.
  - `SceneRouter` (`core/autoload/scene_router.gd`): all scene changes (see `scene-routing-payloads`).
  - `DialogueManager` (`features/dialogue/dialogue_manager.gd`): plays Dialogic timelines by name. It lives in the dialogue feature folder (as the SDD places it) but is a global service, the one allowed exception to "no feature calls another feature's scripts".
- New-game values come from `data/new_game.tres` (`NewGameConfig`), not code.

## Consequences

Feature owners rarely touch the same files. `core/` and `data/` base types need a second reviewer. The run state of a dungeon run is not global: it travels in router payloads, so GameState stays purely persistent.
