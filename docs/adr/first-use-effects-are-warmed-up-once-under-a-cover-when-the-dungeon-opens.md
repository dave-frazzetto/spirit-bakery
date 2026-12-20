---
type: Architecture Decision Record
title: First-use effects are warmed up once under a cover when the dungeon opens
description: FirstUseWarmUp draws a throwaway combat scene, every mid-play effect and the level-up screen once per launch under a black cover when the first dungeon opens, and keeps their materials, so nothing freezes at its first use
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T13:14:00Z
status: stable
lifecycle: accepted
deciders: []
---

# First-use effects are warmed up once under a cover when the dungeon opens

## Status

Accepted

## Context

The game stopped the first time something appeared: in a web build (headless Chrome on a Mac) over a second when the
first fight opened, about a second at Obi's first cast, less for the landing dust and the prologue's music. Three
causes: the combat scene was read from disk at the first fight; the Compatibility renderer compiles a shader, and the
fonts draw each letter at each size, the first time they are really drawn (its ubershader precompilation exists only in
Forward+ and Mobile, and the web needs Compatibility); and the web build converts a whole WAV to a sample at its first
play. Godot also frees a generated shader with the last material that uses it, so Obi's casts (freed after every fight)
and the dust (a new material per landing) compiled again and again.

## Decision

- `FirstUseWarmUp` (`features/dungeon/run/`) runs once per launch, in the first `DungeonRun` (prologue or run), after the
  room is built and before its music, lines and walking. Under an opaque cover it opens a whole throwaway combat scene,
  then draws one of every mid-play effect in the real room (`RoomWorld.warm_up_effects`) and the level-up screen
  (`LevelReveal.warm_up`), a few frames each.
- The whole combat scene and not a list of its effects: measured, a list without the fonts did not shorten the first fight.
- The effects are the real nodes and materials, not copies of their settings, and one material of each kind is kept.
- `SceneRouter.preload_scene(id)` keeps the combat scene loaded. Dust puffs share one material per colour.
- Music and loops use `playback_type` Stream (`FightMusic`, the reveal's ambient), as Pastry Time already does.
- Skipped when instant or headless, with no extra frame: tests and sims run as before.

Rejected: background loading (`load_threaded_request` runs on the main thread in a build without threads), and warming
up on the main menu (the shader variants depend on the room's lights and fog).

## Consequences

- The first dungeon of a launch opens later, under a black screen; the wait moved there, it did not disappear.
- A new effect that first appears in the middle of play must join the warm-up, or it will freeze at its first use.
- The bakery, the shop and Pastry Time are not covered.
