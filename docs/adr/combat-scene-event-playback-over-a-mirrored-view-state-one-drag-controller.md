---
type: Architecture Decision Record
title: 'Combat scene: event playback over a mirrored view state, one drag controller'
description: The combat scene shows a CombatViewState advanced event by event (so animation lags the instantly resolved engine), blocks input while playing, has an instant mode for tests, and routes all drags through one DragController with registered drop zones.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T13:51:44Z
status: stable
lifecycle: accepted
deciders: []
---

# Combat scene: event playback over a mirrored view state, one drag controller

## Status

Accepted

## Context

The engine resolves a whole play (every replay of the sequence, enemy turns, the next draw) instantly, so after one call its state is already final. The scene must still show each activation as a short beat (about 0.2 s), block input meanwhile, and stay testable headless and fast. The brief also asks for one shared drag system with hover feedback.

## Decision

- `CombatViewState` (node-free, `features/combat/scenes/`) is a mirror of what the player SEES. It starts from the engine before `start()` and is advanced one `CombatEvent` at a time by the playback; every label, bar, hand card and sequence entry is refreshed from it, never from the live engine. `diff_against(engine)` proves the mirror equals the engine once all events are applied (used by unit and integration tests, including fuzzed fights). `CombatEvent.hand_index` was added so the mirror can remove the right hand card.
- Playback is a coroutine over the event batch (`CombatScene._present`). Each ACTIVATION gets a lunge tween, each effect event a flash and a number popup, with waits as fractions of `beat_seconds / playback_speed`. `instant` (export, payload key `combat_instant`, or the speed button) skips tweens and waits so the coroutine finishes synchronously; tests rely on it. Input is refused while `is_animating()`; pile viewers also block actions.
- The scene exposes a small test API (`play_hand_card`, `sacrifice_hand_card`, `end_turn`, `begin_drag`/`drag_to`/`drop_at`, `wait_until_idle`, `get_engine`, `get_view_state`) that goes through the same handlers as the UI. `combat_auto_return` (payload key) keeps the scene alive after the fight so tests can inspect it.
- `DragController` owns drag state (dragged hand index, pointer, hovered zone; it draws nothing: the scene points an `AimArrow` from the lifted card to the pointer or the snapped enemy) and knows drop zones only as registered Controls; it reports with signals (`drag_started`, `moved`, `hovered_zone_changed`, `dropped`) and decides nothing. The scene turns hover/drop into sacrifice mana preview, EXTEND/BREAK/UNAFFORDABLE hints (`CombatEngine.preview_play`) and engine calls. Double click on a hand card plays it.
- Sub-scenes: `hand_card`, `combatant_view` (witch, Obi, enemies), `sequence_entry_view`, `sequence_column` and `drop_zone` (share `CombatDropZone`), `pile_viewer`, `number_popup`.

## Consequences

- The view can never leak the end result early, and any divergence between logic and presentation is caught by a cheap equality test.
- Playback adds a second, small model to maintain: a new event type or state field needs a line in `CombatViewState.apply`.
- A headless window does not route the pointer to controls, so tests deliver mouse events to the card view handler and the viewport directly; visual checks use windowed screenshots.
