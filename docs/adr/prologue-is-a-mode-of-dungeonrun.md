---
type: Architecture Decision Record
title: Prologue is a mode of DungeonRun
description: The New Game prologue is DungeonRun in prologue mode (an exported PrologueSettings resource, scene id prologue as an inherited scene), with generic RoomWorld calls for the fall-in and the enemy ambush, rather than a new feature folder.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-04T15:05:18Z
status: stable
lifecycle: accepted
deciders: [owner]
---

# Prologue is a mode of DungeonRun

## Status

Accepted

## Context

The prologue (PRD `prologue`) is a playable scene in a dungeon room: walking, the follow camera, an enemy, the combat
overlay framed on the room, then an ending of its own. Everything except the opening and the ending already exists in
`features/dungeon` (`DungeonRun`, `RoomWorld`). A feature may use only `core/` and `data/`, so a separate
`features/prologue` could not reuse `RoomWorld` or the dungeon host without copying them.

## Decision

- The prologue is a mode of `DungeonRun`: `@export var prologue: PrologueSettings` (new Resource,
  `features/dungeon/data_types/prologue_settings.gd`, instance `data/dungeon/prologue.tres`). Scene id `prologue` is
  `features/dungeon/run/prologue_run.tscn`, an inherited scene of `dungeon_run.tscn` that only sets that field.
- In prologue mode the host builds its map from `PrologueSettings.layout` (`data/dungeon/prologue_map.tscn`, a normal
  `DungeonLayout` with one final stop and no links, played in its own dark room `prologue_room` whose door is a dead end), its throwaway `RunState` from the
  prologue deck and `GameState.max_health` with health set to `start_health`; it emits no run events, skips
  rewards, bones and substance, refuses map / inventory / abandon, and puts the HUD in walk-only mode
  (`DungeonHud.set_walk_only`: the stick and the hint stay for touch play).
- Narrative is not a mode branch (updated by ADR `story-beats-selected-from-data-by-a-story-director`): the host fires
  the same story triggers as a run with `run_mode = prologue` in its context, and the prologue's lines are beats in
  `data/story` with that condition: `prologue_arrival` (`room_entered`, fired after the fall-in), `prologue_ambush`
  (`fight_starting`) and `prologue_defeat` (`fight_lost`, slot `defeat_line`: a fade to black by the StoryDirector, then
  the witch's line), which overrides the default `obi_defeat` by specificity. The encounter intro and the sequence tip
  simply have no prologue beat. `PrologueSettings` keeps only structure (layout, deck, health, fall, ambush, flashback,
  next scene).
- The end (won, lost after the witch's line, or Skip, which calls `StoryDirector.cancel()`) is one guarded path: the
  flashback text on a top canvas layer (50) of `dungeon_run.tscn` (already black when the defeat beat faded to black),
  then `SceneRouter.goto(PrologueSettings.next_scene_id)`.
- `RoomWorld` gets two generic calls usable by any room: `play_fall_in(height, seconds)` (witch and Obi drop onto where
  they stand while `FollowCamera.hold()` keeps the landing view) and `set_ambush(enemy, radius, pop_seconds)`
  (`WorldEnemy.hide_for_ambush` / `reveal`: hidden, not solid, no trigger, until the witch is within the radius; then
  pop-in and the normal `encounter_triggered` path). Without these calls the dungeon behaves as before.

## Consequences

- No duplicated room, camera or combat-overlay code; the prologue follows any change to the dungeon for free.
- `DungeonRun` keeps a few structural `is_prologue()` reads (map, run, HUD, the ending); its narrative branches moved to
  story beats. If more cold-open variants appear, the structural reads should move into a small strategy object.
- The prologue map needs two extra markers so door 0 is shown (doors beyond a node's links are hidden) and the map
  validates; only its first stop is ever played.
- Playthrough tests that press New Game skip the prologue through `RoutedTest.pass_prologue()`.
