---
type: Product Requirements Document
title: Save game
description: 'Resume anywhere: one autosaved game, a boot notice, a saving indicator, Continue.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-15T15:49:49Z
status: stable
lifecycle: approved
owner: []
decisions:
  - single-slot-json-save-in-user-written-on-every-autosave-moment
  - dungeon-resume-is-room-level-and-fights-restart-from-turn-1
  - strict-save-format-versioning-a-mismatch-or-a-missing-resource-discards-the-save
  - scenes-contribute-save-state-through-a-core-scene-registry
---

# Save game

## Status

Approved

## Problem

Every launch starts a new game: the bakery, the deck, the upgrades and the stars are lost when the page or window
closes. The game is played on phones and in the browser, where closing a tab is routine.

## Approach

One autosaved game (no slots), written at the moments listed below, restored by a Continue button on the main menu.
A boot notice before the main menu tells the player what the saving icon means, and a small stirring cauldron at the
right edge under the pause button shows while a save is written. Slice 1 saves everything outside the dungeon; slice 2 resumes
dungeon runs.

## Requirements

- FR-1 One save at `user://save.json` (JSON), written whole and immediately (ADR
  `single-slot-json-save-in-user-written-on-every-autosave-moment`). Web persistence is IndexedDB through `user://`.
- FR-2 Autosave at: start and end of every fight, entering a new room, end of a run (back in the bakery), waking up on
  a new day, Pastry Time results, the start and end of a cafe session (and, silently, while its earnings are recorded),
  buying an upgrade, lighting a star, arriving in the bakery or the shop front (this also covers the end of the
  intro), going back to the main menu, a manual save, and the page or window losing focus or being hidden.
- FR-3 Only registered scenes are saved (`SaveScenes`): the bakery, shop front, Pastry Time, shift results and the
  dungeon. The prologue, intro, main menu, Grimoire, Combat Test and debug menu never read or write the save.
- FR-4 Continue reopens the saved scene. Pastry Time and its results continue in the bakery: a shift cut short never
  happened (nothing consumed, cauldron hot, plan not saved). A cafe session cut short lands in the shop front,
  closed, the session already counted and the earnings recorded so far kept. A dungeon save resumes the run at room
  level (FR-13, ADR `dungeon-resume-is-room-level-and-fights-restart-from-turn-1`).
- FR-5 Strict format: `SaveFile.SAVE_VERSION` is bumped whenever the saved shape changes. A different version, a
  corrupt file or any missing resource (a card, recipe, upgrade, star, scene) discards the save at launch and the main
  menu says once that the saved game was removed (ADR
  `strict-save-format-versioning-a-mismatch-or-a-missing-resource-discards-the-save`). GameState is never left
  half loaded. The saved dungeon run is checked at launch too, before Continue is offered, through the scene's
  validator (ADR `save-scenes-validate-their-resume-data-at-launch-through-a-core-registry`): a run that cannot be
  restored (a node, card or map that changed) discards the whole save like any other load problem (GameState back
  to a fresh game, the one-time discard notice).
- FR-6 Main menu: Continue (first, focused) only when a save exists. New Game with a save is a two-press confirm
  ("Start a new game? Your saved game will be lost."); confirming deletes the save at once. The prologue is never
  saved; the first save is the bakery after the intro.
- FR-7 The game menu has "Save game" (hidden in the prologue, the intro and scenes that cannot be resumed faithfully);
  going back to the main menu saves first.
- FR-8 Boot notice before the main menu on every launch: "This game saves automatically. When this icon appears, the
  game is saving. Please don't close the page or turn off your device while it is shown." About 3 s, any click, tap or
  key skips it.
- FR-9 Saving indicator: the bakery cauldron with a stirring ladle, bottom-right, no text, fades in and out above every
  scene; red when the write failed. Not shown for the tab-hidden, main-menu and progress saves.
- FR-10 Debug menu: a two-press "Delete save"; the fresh and end-game starts replace the save at once; other debug
  edits do not save by themselves.
- FR-11 Saving is off in headless runs and with the user argument `--no-save`, so tests, sims and capture runs never
  touch the player's file.
- FR-12 Not saved: the planned shift, the last shift result, the rhythm calibration and scene-local state (open
  panels, positions, the live cafe session, held items, espresso state). Once-per-run story records are saved only
  inside a dungeon run, so a resume does not repeat lines already told.
- FR-13 Dungeon resume. The run is saved at room level (deck, HP, bones, Obi level, current node, visited nodes, used
  perks, gains, wells fed, shop stocks, rng, the current room's gathering spots and defeated enemies). A fight is
  checkpointed when it starts: a save during the fight or its closing dialogue restarts that fight at once on
  Continue, from turn 1, with the HP, deck and seed it started with (never a free win). An Obi card offer on screen
  comes back with the same cards. Overlays (perk, shop, well, inventory, map, deck) close on resume; their effects
  are already in the run. A room whose arrival lines had not finished replays them. The witch resumes at the room's
  spawn point. A run that ended is saved as the bakery. Merged cards are saved as their recipe and the rng as text,
  so the next rolls match an uninterrupted run.

## Non-Goals

Settings (calibration, volume, touch mode), export or import, several slots, cloud saves, migrating old saves.

## Success Metrics

A game quit at any autosave moment continues where it was; a save from another version is never half loaded.

## Open Questions

None for slice 1.
