---
type: Architecture Decision Record
title: Single-slot JSON save in user:// written on every autosave moment
description: One JSON file at user://save.json, written whole at every autosave moment (and on tab hide); web writes in place, desktop through a temporary file.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-15T15:49:49Z
status: stable
lifecycle: accepted
deciders: []
---

# Single-slot JSON save in user:// written on every autosave moment

## Status

Accepted

## Context

The game ships to desktop and as a mobile web build. Players close tabs and apps without warning, so a save that
waits for "save and quit" loses progress.

## Decision

- One file, `user://save.json`: `{"version", "saved_unix", "game": {"state", "scene", "dungeon"}}`. `state` is the
  flat GameState snapshot built by `GameStateCodec` (ids are Strings, also dictionary keys; cards are stored by
  resource path). No slots, no export.
- It is written whole at every autosave moment (PRD `save-game` FR-2) through `SaveGame.save_now(reason)`, plus a
  silent throttled `save_soon` while a cafe session records earnings, and on window focus loss, close request, app
  pause and (web) page `visibilitychange` / `pagehide`.
- Desktop writes `save.json.tmp` and renames it over the save, so a crash never leaves half a file. The web build
  writes the real file in place and closes it: Godot syncs IndexedDB when a file is closed, a rename is not synced.
  The sync is asynchronous, so a hard tab close right after a write can still lose that last write; the many autosave
  moments and the boot notice ("do not close the page while the icon shows") mitigate it.
- Saving is disabled in headless runs and with `--no-save`, so tests never touch the developer's file.

## Consequences

Simple and diff-able. A very large pantry or log is still tiny. Progress inside a single scene that is not an
autosave moment is lost on a crash.
