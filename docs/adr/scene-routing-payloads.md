---
type: Architecture Decision Record
title: Scene routing with payloads and return-to-caller
description: SceneRouter maps scene ids to paths, hands payloads via receive_payload() before _ready, and called scenes (combat, perks) return to the caller with a merged result payload.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T13:02:08Z
status: stable
lifecycle: accepted
deciders: []
---

# Scene routing with payloads and return-to-caller

## Status

Accepted

## Context

Combat and perk scenes are reused from several callers (dungeon, combat test scene) and must report results without knowing who called them. Scenes must not load each other's `.tscn` files.

## Decision

- `SceneRouter.SCENES` maps scene ids (`&"combat"`, `&"dungeon"`, ...) to paths; it is the only place that knows feature scene paths.
- `SceneRouter.goto(id, payload)` instantiates the scene and calls `receive_payload(payload)` on its root *before* it enters the tree, so `_ready()` can use it.
- `SceneRouter.preload_scene(id)` loads a scene early and keeps it, so a later `instantiate` or `goto` does not stop the game to read it (ADR `first-use-effects-are-warmed-up-once-under-a-cover-when-the-dungeon-opens`).
- A called scene receives `return_scene` and `return_payload`; when done it calls `SceneRouter.return_to_caller(result)`, which routes to `return_scene` with `return_payload` merged with the result.
- Combat's contract is two core classes: `CombatRequest` (encounter, deck, health, max health, familiar, rng seed) in the payload under `combat_request`, and `CombatResult` (won, health, turns) under `combat_result`.
- Tests call `SceneRouter.set_host(node)` so routed scenes are parented under a test node and the test runner is never freed.

## Consequences

Combat knows nothing about the dungeon; the dungeon's run state rides in `return_payload`. Payloads are untyped dictionaries with documented constant keys, which is flexible but checked only at runtime.
