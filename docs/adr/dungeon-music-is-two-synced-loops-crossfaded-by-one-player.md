---
type: Architecture Decision Record
title: Dungeon music is two synced loops crossfaded by one player
description: A dungeon run plays an exploration and a combat loop of equal length in one AudioStreamSynchronized from the run's start; a fight only crossfades their volumes. The way to the boss fades them by the witch's place, and the boss fight has its own track on a second player. The prologue keeps its own music.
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
- The host `DungeonRun` only says what is happening: `start()`, `start_fight()` when an enemy is touched (at once on
  a run resumed inside a fight), `end_fight()` when the fight is won, `fade_out()` when it is lost. The crossfade
  is equal power; its maths is the node-free `MusicMix`, the rules of what is heard when the node-free
  `DungeonMusicLevels` (both in `features/dungeon/logic/`).
- Every number is in `DungeonMusicSettings` (`data/dungeon/dungeon_music_settings.tres`): the two streams, volume, a
  trim per loop, and the four fade times.
- The prologue is untouched: `DungeonMusic.start()` is never called there, so the room is silent and the boss fight
  plays `PrologueSettings.combat_music` through the `FightMusic` node as before.
- The music keeps playing while the game menu pauses the tree, and restarts from the top with every run (its position
  is not saved).

### Amended 2026-12-31: the way to the boss, his own track, silence after him

The owner wants the music gone by the middle of the boss's corridor, silence until the fight, and then the boss's music.

- **The corridor fades by place, not by time.** Every frame the host passes on `RoomWorld.get_boss_progress()` (0 before the
  corridor and in the rooms beside it, 1 at its end and in the arena). The exploration loop falls evenly from full at 0 to
  nothing at `silent_at` (0.5) and comes back when she walks back. `follow_seconds` limits how fast it may change, so
  being placed somewhere is a short fade and not a jump. Rejected: a timed fade started by a trigger, which does not know how
  fast she walks or that she turned round. Only the exploration loop is held down: a common fight in the corridor is heard.
- **The boss track is a second player**, the child `Boss` of `DungeonMusic`, because it has another length than the loops and
  starts from its beginning. Field `boss` of `DungeonMusicSettings`, with its own trim and fades; for now the prologue's
  fight music, a longer track later is that one field. `DungeonMusic.start_boss_fight()` is the one call; calling
  it again while the track is on changes nothing, so the summon starts it as the view shakes, before
  the fight does (`the-boss-is-summoned-by-pressing-the-pentagram`).
- **After the boss there is silence until the bakery**, on the way back and in any fight left in that room too. It is read
  from the room (`RoomWorld.is_boss_beaten()`: no living boss, the pentagram is open), not remembered, so a resumed run is right
  without saving anything. A lost boss fight fades like any other.
- While nothing can bring the loops back they are paused, never restarted: they stay in step.

## Consequences

- A new mix replaces the two OGG files; they must have the same length or the loops drift apart at the first wrap.
- Offers, perks, the map and the summary count as exploring. A different mood for any of them is a new call on
  `DungeonMusic`, not a new player.
- Whatever changes when the pentagram opens must keep `is_boss_beaten()` false until the boss is beaten, or the corridor
  is silent from its start.
- Leaving the dungeon (abandon, the summary's button) cuts the music with the scene change.
