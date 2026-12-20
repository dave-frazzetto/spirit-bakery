---
type: Architecture Decision Record
title: Scenes contribute save state through a core scene registry
description: The live scene registers a provider and a continue-as id in core SaveScenes; SaveGame asks the registry what to write, never SceneRouter.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-15T15:49:50Z
status: stable
lifecycle: accepted
deciders: []
---

# Scenes contribute save state through a core scene registry

## Status

Accepted

## Context

`core` must not import features, yet the save must know which scene is live and what only that scene knows (later, a
dungeon run). The debug menu solved the same problem with `LiveSession` (ADR
`debug-menu-reaches-the-live-run-through-a-core-contract`).

## Decision

`SaveScenes` (`core/save/`) is a static registry with ONE active entry: a scene registers in `_ready`
(`register(owner, id, provider, continue_as, manual_save)`) and unregisters in `_exit_tree` (only the registering owner
clears it). `SaveGame` reads `SaveScenes.snapshot()` to know where Continue goes and what the scene contributed; it
never reads `SceneRouter.current_scene_id`, which is stale while a scene's `_ready` runs. `continue_as` maps scenes
that cannot be resumed (Pastry Time, shift results, the dungeon in slice 1) to the bakery; `manual_save` false hides
the game menu's Save game. A resumed scene finds its saved data in its payload under `SaveScenes.KEY_RESUME`. Scenes
never registered (prologue, intro, main menu, Grimoire, Combat Test, debug menu) are never saved.

## Consequences

Autosave call sites are one line (`SaveGame.save_now(reason)`) and are no-ops outside registered scenes.
