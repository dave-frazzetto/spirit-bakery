---
type: Architecture Decision Record
title: A lost run brings home three kinds and an abandoned run never happened
description: After a lost fight the witch picks up to three kinds of the ingredients this run gathered (`GameState.carry_home_kinds`), each in full, on a scene of its own that a save comes back to; Abandon run asks first and brings back the whole GameState from before the run, from a snapshot in the save's own shape stored with the run
tags: []
generated:
  by: arkouda/0.8.0
  at: 2027-01-02T00:22:05Z
status: stable
lifecycle: accepted
deciders: []
---

# A lost run brings home three kinds and an abandoned run never happened

## Status

Accepted

## Context

A lost and an abandoned run both kept everything gathered, so a defeat cost nothing and leaving mid-fight was a free way home
(Trello 199). The owner wants a defeat to cost most of the ingredients, and Abandon to be a real undo instead of a way round it.

## Decision

**Lost run**

- The witch keeps up to `GameState.carry_home_kinds` KINDS of the ingredients this run gathered, each in its full amount. The
  number starts from `NewGameConfig.carry_home_kinds` (3) and is saved, so an upgrade can raise it.
- Only what this run gathered is at risk: what was in the pantry before stays, also of the same kind. Substance is always kept.
  Discovered ingredients stay discovered. Bones, cards and levels end with every run, as before.
- The rules are node-free (`BringHome`). The choice is a scene of its own, `bring_home` (today's inventory on a covered background),
  not an overlay of the dungeon: it has no Abandon action, the 3D room is gone, and it saves and resumes like any other scene.
  Its saved data is what the run gathered; the pantry keeps everything until "Yes".
- There is no way round it. From the moment the rules settle the fight as lost (`CombatScene.fight_lost`, before the killing blow and the
  banner are shown) a save continues at that scene (`SaveScenes.KEY_CONTINUE_DATA` lets a
  redirect carry data), the game saves at once, and the run can no longer be abandoned.
- It is skipped when the run gathered nothing but Substance.

**Abandoned run**

- The pause menu asks first and says what is lost (`ConfirmPanel`, shared with the bring-home screen), instead of a second press.
- Then GameState is again what it was before the run, that day's expedition included. Only the story flags stay: a line that was
  heard stays heard.
- The snapshot is `GameState.to_dict()`, taken before the run changes anything, and is stored in the run save as `before`
  (`RunUndo`). No list of fields exists that could be forgotten: what the save knows is undone.

`SaveFile.SAVE_VERSION` goes to 10.

Rejected: a list of what the run changed (easy to forget a field); taking everything out of the pantry at the defeat and giving the
picks back (two places hold the truth); an overlay in the dungeon scene (its pause menu and its save would both need exceptions).

> Amended 2027-01-02 by ADR `every-monster-drops-its-own-ingredient-and-substance-is-no-longer-an-item`: there is no Substance to keep
> any more. Every kind the run gathered or won counts towards the limit, and the saved data has no `kept` part (`SAVE_VERSION` 11).

## Consequences

- A hopeless fight can still be abandoned until the killing blow. That gives up the whole run, Substance included, and the day's
  expedition is open again with a new map.
- Anything changed through the debug menu during a run is undone too when it is abandoned.
- The economy sim still counts everything gathered in a lost run.
- Amends `abandon-run-lives-in-the-pause-menu-and-works-from-any-state` and
  `abandoning-the-first-run-teaches-the-cauldron-through-a-flag-only-story-beat-fired-at-once`.
