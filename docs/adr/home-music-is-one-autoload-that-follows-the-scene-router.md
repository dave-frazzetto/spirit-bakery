---
type: Architecture Decision Record
title: Home music is one autoload that follows the scene router
description: One loop plays in every scene except a list of silent ones (dungeon, prologue, combat, Pastry Time); the HomeMusic autoload follows SceneRouter.scene_changed, fades, pauses and resumes.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T14:08:38Z
status: stable
lifecycle: accepted
deciders: []
---

# Home music is one autoload that follows the scene router

## Status

Accepted

## Context

Everything outside the dungeon was silent. The owner wants one piece (two piano and flute themes, arranged into 56 bars
at 110 BPM, about two minutes) in the main menu, the intro, the bakery, the shop and so on, without a cut at every scene
change. The dungeon, the prologue's fight and Pastry Time have their own music.

## Decision

- `HomeMusic` (`core/autoload/home_music.tscn`) is an `AudioStreamPlayer` autoload on the Music bus. It listens to
  `SceneRouter.scene_changed`; scenes never call it. Rejected: a player per scene (the music would restart with every
  door) and calls from each scene (a new scene would be silent until somebody remembered it).
- Silence is the exception: `HomeMusicSettings` (`data/audio/home_music_settings.tres`) lists the silent scenes
  (`boot_notice`, `dungeon`, `prologue`, `combat`, `combat_test`, `pastry_time`), so a new scene has the music by itself.
  The shift results wait a few seconds, so their jingle is heard alone.
- In a silent scene it fades out and pauses; afterwards it goes on from where it stopped, not from the top.
- The loop is rendered from Reaper as a second pass (note tails wrap round the loop) to OGG, like the dungeon loops, and
  is streamed (`playback_type`), so the web build never decodes two minutes at once.

## Consequences

- A scene with its own music must be added to `silent_scenes`.
- A debug menu opened over a dungeon run does not change the scene id, so the home music stays silent there.
