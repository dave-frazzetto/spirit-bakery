---
type: Architecture Decision Record
title: Debug menu reaches the live run through a core contract
description: LiveSession in core/debug holds LiveRunControl and LiveFightControl, registered by the dungeon host and the combat scene, so the debug menu edits the expedition deck, stars, max HP and HP without reaching into another feature
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-14T10:05:40Z
status: stable
lifecycle: accepted
deciders: []
---

# Debug menu reaches the live run through a core contract

## Status

Accepted

## Context

The debug menu (`features/debug_menu`) edits `GameState` directly. During an expedition the run works on its own copy (`RunState.deck`, health, `FamiliarModifiers` fixed at the run start), so a debug deck or star change did nothing until the next run, and the witch's HP could not be changed in a live fight. The module rule forbids a feature from using another feature's internals (`features/dungeon`, `features/combat`); both are only reachable through `core/`.

## Decision

- `core/debug/` holds a narrow contract: `LiveRunControl` (run deck get / set, health, base max HP, refresh the lit stars) and `LiveFightControl` (witch health in the live fight) are no-op base classes; `LiveSession` is the static registry (`run`, `fight`).
- `DungeonRun` registers a `DungeonRunControl` (non-prologue runs only) and unregisters it on exit; `CombatScene` registers a `CombatFightControl` for each fight. The debug menu only reads `LiveSession`; outside a run or fight the registry is empty and its behaviour is unchanged.
- The rules stay node-free and unit tested: `RunState.apply_familiar_modifiers` / `set_base_max_health` (max HP = base + star bonus, current HP moves by the same delta, never below 1 for a living witch, clamped to the new max), `RunState.set_health`, `CombatEngine.set_witch_health` (0 goes through `handle_death`, the normal loss path).
- Changes apply from the next fight; `GameState.deck` is never touched by a run edit. A run set to 0 HP, or a fight set to 0, is lost when the game menu closes (`EventBus.game_menu_closed`), because the tree is paused while the debug menu is open: the run plays `obi_defeat` and goes home exactly as after a lost fight.

## Consequences

- The debug menu stays free of dungeon and combat code; a new live thing to edit is a new method on a control.
- Two hosts may not both register (the latest wins, an older one cannot unregister a newer one).
- The prologue is not editable (it is not a run).
