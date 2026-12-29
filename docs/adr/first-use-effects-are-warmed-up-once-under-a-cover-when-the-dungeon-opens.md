---
type: Architecture Decision Record
title: First-use effects are warmed up once under a cover when the dungeon opens
description: BootWarmUp loads every screen and draws its letters, a bare copy of each screen and a whole fight behind the boot notice; FirstUseWarmUp draws what needs a dungeon room under a cover when the first dungeon opens; both keep the materials, so nothing freezes at its first use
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

The owner accepts one long first loading (up to about 20 seconds) if the game then runs smoothly, so it happens in two places:

- `BootWarmUp` (`core/ui/boot_notice/`) runs at launch behind the boot notice, which shows the percentage and stays until
  it is done. It loads and keeps every screen (`SceneRouter.preload_scene`) and the dialogue files
  (`DialogueManager.preload_assets`), draws every letter of every text role but the huge one, one bare copy of each
  screen, and a whole throwaway fight.
- A bare copy (`SceneRouter.instantiate_bare`) is the scene without its root script. The root is what saves, registers,
  sets flags and starts story beats, so drawing the copy changes nothing. The notice swallows all input meanwhile.
- `FirstUseWarmUp` (`features/dungeon/run/`) runs once per launch, in the first `DungeonRun` (prologue or run), after the
  room is built and before its music, lines and walking. Under an opaque cover it draws one of every mid-play effect in the real room (`RoomWorld.warm_up_effects`) and the level-up screen
  (`LevelReveal.warm_up`), a few frames each.
- The whole combat scene and not a list of its effects: measured, a list without the fonts did not shorten the first fight.
- The effects are the real nodes and materials, not copies of their settings, and one material of each kind is kept.
- Dust puffs share one material per colour.
- Music and loops use `playback_type` Stream (`FightMusic`, the reveal's ambient), as Pastry Time already does.
- Skipped when instant or headless, with no extra frame: tests and sims run as before.

**Amended** by [the dungeon look](the-dungeon-look-is-one-biome-resource-per-depth-drawn-as-flat-unlit-cut-outs.md): rooms differ in light
and glow, and each mix is another shader, so the room's effects are drawn with and without a lamp and with and without glow,
for every biome in the first room.

Rejected: background loading (`load_threaded_request` runs on the main thread in a build without threads), and drawing
the dungeon's effects at launch too (their shader variants depend on the room's lights and fog).

## Consequences

- Every launch waits at the boot notice (about 15 seconds in headless Chrome on the owner's Mac), and the first dungeon
  opens a little later; the wait moved there, it did not disappear.
- Every screen stays in memory for the whole launch: about 25 MB of textures more, before the letters.
- A new effect that first appears in the middle of play must join the warm-up, or it will freeze at its first use.
- Side effects belong in a screen's root script, not in its children: a child that saves or sets a flag in `_ready`
  would do it at launch. A new screen joins the lists in `BootWarmUp`.
- Opening a screen still takes a moment while it is built; that is not a first-use cost.
