---
type: Architecture Decision Record
title: Save scenes validate their resume data at launch through a core registry
description: SaveScenes.RESUME_VALIDATORS names a validator script per scene id (core never imports a feature); a run that cannot be resumed is dropped at launch, the rest of the save kept, Continue opens the bakery
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-15T16:19:51Z
status: stable
lifecycle: accepted
deciders: []
---

# Save scenes validate their resume data at launch through a core registry

## Status

Accepted.

## Context

The save is read at launch, before the main menu offers Continue. The dungeon's saved run (a `RunState` plus room
state) can only be checked against the map and the card files by feature code, but `core/` must not import
`features/`. A run that no longer fits (a designer renamed a map node, moved a card) must be found at launch, not
when Continue is pressed.

## Decision

`SaveScenes.RESUME_VALIDATORS` maps a scene id to the path of a script with a
`static func validate_resume(data: Dictionary) -> String` ("" = usable, else why not), the same pattern as
`SceneRouter.SCENES` (core names a feature path by string). `SaveGame` calls `SaveScenes.validate_resume` after the
game state loaded. The dungeon's validator is `RunSave` (it decodes the run strictly: map, ids, chain of visited
nodes, cards, numbers). A failure is strict like every other load problem (ADR
strict-save-format-versioning-a-mismatch-or-a-missing-resource-discards-the-save): the whole save is deleted,
GameState goes back to a fresh game and the main menu shows the one-time discard notice.
A provider that cannot describe its scene right now returns `{SaveScenes.KEY_CONTINUE_AS: scene_id}` instead of data.

## Consequences

Continue only ever opens a run that decodes; a decode failure at Continue time is practically impossible. A map,
card or id change that breaks a saved run throws the save away, which the owner accepted for the prototype (saves
are disposable). Alternatives rejected: validating only at Continue (the player sees a broken Continue), moving
`RunState` into core (drags the dungeon data types with it), dropping only the run and keeping the rest (softer
than the strict rule the owner chose).
