---
type: Architecture Decision Record
title: Player settings live in user://settings.cfg through a settings autoload, separate from the save
description: 'Player settings (first: Disable camera movements) live in a ConfigFile at user://settings.cfg read and written by the PlayerSettings autoload; they survive New Game and Delete save and are not part of the save game'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-18T12:57:18Z
status: stable
lifecycle: accepted
deciders: []
---

# Player settings live in user://settings.cfg through a settings autoload, separate from the save

## Status

Accepted

## Context

The owner wants a player-facing switch, "Disable camera movements" (no push-ins and no kicks in fights; PRD
`behind-the-party-combat-camera-and-card-flights`). A setting is not game progress: it must not be reset by New Game or
Delete save, and it must not bump the save version. The game had no settings store.

## Decision

- Player settings live in a `ConfigFile` at `user://settings.cfg` (section `graphics`, key `disable_camera_movements`,
  default off). A web preview under `/preview/<name>/` uses `settings_<name>.cfg`, like its save.
- `SettingsFile` (`core/settings/`) is the node-free static reader and writer (`path_override` for tests; a missing or
  corrupt file, or a value of the wrong type, gives the defaults). The `PlayerSettings` autoload
  (`core/autoload/player_settings.gd`, no `class_name`) holds the values, emits `changed(key)` and writes on every change.
- It never touches `GameState` or `SaveGame`: New Game and Delete save leave it alone, and it is not in `SAVE_VERSION`.
- `PlayerSettings.persist` is off in headless runs and with `--no-save`, so tests write nothing. Editor-build runs DO
  write (unlike the save), so the owner's setting survives them; windowed test and screenshot scripts set `persist = false`
  or a `path_override`.
- The Settings panel is opened from the `GameMenu`'s Settings button (a "Graphics" heading with the switch).

Rejected:

- Storing settings in the save: they would reset with New Game and vanish with Delete save.
- A settings section in `project.godot` or a Resource: not writable in an exported build.

## Consequences

- The Settings panel is reachable only where the `GameMenu` is (in game), not from the main menu, so a player cannot
  open it before their first fight. A main-menu Settings button is left to the owner to decide.
- Later settings (audio, accessibility) add a key to `SettingsFile` and a field to `PlayerSettings`.
