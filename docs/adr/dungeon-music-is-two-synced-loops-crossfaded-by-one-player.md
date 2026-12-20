---
type: Architecture Decision Record
title: Dungeon music is two synced loops crossfaded by one player
description: A dungeon run plays an exploration and a combat loop of equal length in one AudioStreamSynchronized from the run's start; a fight only crossfades their volumes. The prologue keeps its own music.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T12:24:43Z
status: stable
lifecycle: accepted
deciders: []
---

# Dungeon music is two synced loops crossfaded by one player

## Status

Accepted

## Context

The dungeon had no music outside the prologue's boss fight. The owner composed two mixes of the same piece in Reaper
(119 bars at 100 BPM, 285.6 s): EXPLORATION (percussion, theme 1, theme 2) and COMBAT (harder percussion, the combat
theme, theme 2). A fight can start at any moment of a run, and the change between the two must be smooth, so both
have to stay in step for the whole run.

## Decision

- Both mixes are rendered from the same time range with no tail (Reaper's second pass, so note tails wrap round the
  loop) to files of exactly the same length, and stored as OGG Vorbis in `assets/audio/music/` (Git LFS,
  `dungeon_exploration.ogg`, `dungeon_combat.ogg`, loop on in their import). The 50 MB WAV renders stay outside the
  repository: OGG keeps the web build small and loops without a gap in Godot.
- `DungeonMusic` (`features/dungeon/run/dungeon_music.gd`, a node of `dungeon_run.tscn` on the Music bus) puts both
  in one runtime `AudioStreamSynchronized` on one player, started when a real run starts or resumes. Both loops always
  play; only their volumes change. This is the pattern Pastry Time already uses for its stems (ADR
  `night-shift-song-pipeline-stems-and-gated-theme`). Rejected: two players started together (they can drift), and
  `AudioStreamInteractive` (its transitions restart or switch clips, they do not keep two full mixes running).
- The host `DungeonRun` only says what is happening: `start()`, `set_combat(true)` when an enemy is touched (at once on
  a run resumed inside a fight), `set_combat(false)` when the fight is won, `fade_out()` when it is lost. The crossfade
  is equal power; its maths is the node-free `MusicMix` (`features/dungeon/logic/`).
- Every number is in `DungeonMusicSettings` (`data/dungeon/dungeon_music_settings.tres`): the two streams, volume, a
  trim per loop, and the four fade times.
- The prologue is untouched: `DungeonMusic.start()` is never called there, so the room is silent and the boss fight
  plays `PrologueSettings.combat_music` through the `FightMusic` node as before.
- The music keeps playing while the game menu pauses the tree, and restarts from the top with every run (its position
  is not saved).

## Consequences

- A new mix replaces the two OGG files; they must have the same length or the loops drift apart at the first wrap.
- Offers, perks, the map and the summary count as exploring. A different mood for any of them is a new call on
  `DungeonMusic`, not a new player.
- Leaving the dungeon (abandon, the summary's button) cuts the music with the scene change.
