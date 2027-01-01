---
type: Architecture Decision Record
title: Game menu is a global overlay autoload
description: 'The in-game menu (Resume, scene actions, Main menu, Debug) is one GameMenu autoload scene in core/ui: a CanvasLayer that pauses the tree, opened by the Esc nobody else used or a per-scene positioned corner button; scenes with their own clock follow EventBus.game_menu_opened / game_menu_closed.'
tags: [ui, input, autoload]
generated:
  by: arkouda/0.8.0
  at: 2026-12-09T19:28:52Z
status: stable
lifecycle: accepted
deciders: [owner]
---

# Game menu is a global overlay autoload

## Status

Accepted. Amended by `one-pause-button-at-one-place-top-right`: the corner button no longer has a position per scene, there is no
`corner_position_by_scene`, and `is_over_corner_button()` is now `is_over_pause_button()`.

## Context

The owner wants a menu reachable from anywhere in the game, with Esc or a button in a screen corner, offering at least
Resume, back to the main menu and the debug menu. Until now only Pastry Time had a pause (its own `PastryPauseMenu`:
Resume, Abandon the shift); every other scene had nothing, and the debug menu was reachable only from the main menu.
`.claude/CLAUDE.md` rule 8 keeps autoloads for global, scene-independent services with no scene UI in them. Touch
mode needs a visible button, since there is no Esc on a phone.

Alternatives considered:
- One menu instance in every scene: the same nodes copied into many scenes, easily forgotten in a new scene, and every
  scene's Esc handling would have to repeat the open / close logic.
- Keeping Pastry Time's own pause next to a global menu: two different menus, both on Esc.

## Decision

- One `GameMenu` autoload, the scene `core/ui/game_menu/game_menu.tscn`: a CanvasLayer (layer 50, above Dialogic's 20)
  with `process_mode` ALWAYS. Opening pauses the tree (`get_tree().paused`). It lists Resume, the current scene's
  actions, Main menu and Debug. Main menu routes by id through `SceneRouter`.
- Debug does not switch scenes: the menu builds the debug menu with `SceneRouter.instantiate(&"debug_menu",
  {overlay: true})` and shows it in its own layer over the scene, which stays paused and untouched. The debug menu's
  Back (or Esc) emits `back_requested` and the game menu comes back, with the scene exactly as it was (mid-run,
  mid-fight, mid-song). A debug action that routes (fresh game, go to the bakery, Combat Test) closes the overlay and
  unpauses, like Main menu. Debug changes reach the paused scene only through the `EventBus` signals it already listens
  to. Opened from the main menu, the debug menu is a routed scene as before and Back returns to the main menu.
- Esc opens it through `_unhandled_input`. The current scene is later in the tree than the autoloads, so it sees Esc
  first: a scene that uses Esc (to close a panel, cancel a tour or confirm leaving) consumes it, and the menu opens only
  on an Esc nobody used. Esc or Resume closes it again.
- A corner button opens it with the mouse or a finger. It sits top-left by default, and an `@export` dictionary gives a
  position per scene id, so it stays clear of each scene's HUD. The dungeon position also clears the combat overlay,
  because a dungeon fight keeps the scene id `dungeon`.
- The main menu, the debug menu and the grimoire have no game menu: they are menus themselves
  (`hidden_in_scenes`).
- Scenes can add their own actions with `GameMenu.add_scene_action(label, callable)`. The callable must be a method of
  the scene root; the menu drops the action when another scene becomes current.
- Contract for scenes with their own clock: `EventBus.game_menu_opened` and `EventBus.game_menu_closed(resumed)`.
  `resumed` is false when the menu closes for a scene switch or a scene action, so the scene does not restart.
- Pastry Time drops `PastryPauseMenu` and its touch pause button. Its song stops when the menu opens and comes back
  after a count-in when the menu resumes. "Abandon the shift" is its scene action. Losing window focus opens the menu.

## Consequences

- Rule 8 has one deliberate exception: an autoload that owns UI. It holds no gameplay state or rules: it only pauses,
  routes and calls back.
- A new scene gets the menu for free. If the corner button covers its HUD, the scene gets an entry in
  `corner_position_by_scene`. A scene whose clock must not run while paused, or that reads raw touches, listens to the
  two signals or skips `GameMenu.is_over_corner_button()`.
- A debug change made over a paused scene can leave that scene stale when it resumes (accepted, debug only). For
  example, "Sleep now" during a live cafe session lets the session keep selling into the new day, and a deck or max HP
  change mid-run is ignored by the run's own `RunState`. Use "Go to bakery" when the scene must be rebuilt from
  `GameState`.
- Leaving through Main menu (or a debug action that routes) mid-run is like quitting: whatever is already in `GameState` stays, and the run is
  gone.
- The Debug button lets testers jump into the debug menu from anywhere, during the whole prototype (as with ADR
  `debug-menu-in-the-main-menu`).
