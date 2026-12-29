---
type: Architecture Decision Record
title: The game mutes the Master bus while its window is in the background, by a player setting that defaults to on
description: PlayerSettings.mute_in_background (default true, user://settings.cfg, audio section, a switch in the Settings panel) mutes the Master bus on the focus-out notification and unmutes it on focus-in
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T20:00:00Z
status: stable
lifecycle: accepted
deciders: []
---

# The game mutes the Master bus while its window is in the background, by a player setting that defaults to on

## Status

Accepted. Extends `player-settings-live-in-user-settings-cfg-through-a-settings-autoload-separate-from-the-save`.

## Context

Music and sounds kept playing when the player switched to another window or tab, in the desktop build and the web build.

## Decision

- `PlayerSettings.mute_in_background` is a bool, **true by default**, stored in `user://settings.cfg` under `[audio]` and shown as
  the switch "Mute in the background" of the Settings panel (`SettingsFile.SECTIONS` now maps each key to its section).
- The autoload listens to `NOTIFICATION_APPLICATION_FOCUS_OUT` / `FOCUS_IN` and mutes the **Master** bus while the window is
  unfocused and the setting is on (`set_in_background`, `_apply_mute`). Every sound plays through the Master bus, so music,
  effects and dialogue are all silenced together. Switching the setting off while in the background unmutes at once.
- It is not saved with the game and survives New Game and Delete save, like the other player settings.

## Consequences

- With the setting off, nothing changes from before.
- A web build embedded in an iframe also mutes when the player clicks outside the frame, since the browser reports that as a
  focus loss. Pastry Time still pauses on focus loss by its own rule.
