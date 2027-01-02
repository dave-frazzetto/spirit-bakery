---
type: Architecture Decision Record
title: Abandoning the first run teaches the cauldron through a flag-only story beat fired at once
description: "A first run abandoned before any defeat or baking gets its own bakery lines (`beat_bakery_after_abandon`) and the cauldron glow: `DungeonRun.abandon()` announces the new trigger `run_abandoned`, whose beat only sets the flag `first_abandon_hint`; a fire whose beats only set flags plays at once instead of queueing; the first defeat stays independent."
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-25T09:11:20Z
status: stable
lifecycle: accepted
deciders: []
---

# Abandoning the first run teaches the cauldron through a flag-only story beat fired at once

## Status

Accepted

## Context

A first defeat plays Obi's lines, then his bakery part, and the cauldron glows until it is used. A player who abandoned
the first run instead came home to nothing: no line and no glow, so nobody pointed at the cauldron (playtest bug card).
Abandoning is not dying, so the defeat's lines ("Am I dead?") do not fit, and the first real defeat must still play in full.

`DungeonRun.abandon()` cancels the playing beats and leaves the scene in the same frame. A normal
`StoryDirector.fire` waits behind a cancelled beat that is still winding down, so a flag set by it could come after the
bakery has already chosen its arrival lines.

## Decision

- New trigger `run_abandoned`, fired without waiting by `DungeonRun.abandon()` for a real run that is not already won.
- Beat `run_abandoned_first` only sets the flag `first_abandon_hint`: once per save (`first_abandon_seen`), and only
  while no defeat was seen (`first_defeat_seen`), Obi's recipe tour was not shown (`night_shift_tour_seen`) and no Pastry
  Time was played (`pastry_time_intro_seen`). A player who already bakes hears nothing.
- Beat `beat_bakery_after_abandon` plays on `bakery_entered` while that flag is set, once per save. `obi_bakery_nudge`
  stays silent while either hint is on.
- The bakery treats `first_defeat_hint` and `first_abandon_hint` alike (`HINT_FLAGS`): the glow waits for a known recipe
  and using the cauldron clears both.
- `BeatAction.is_immediate()` (true for `SetFlagAction`): when every beat a fire selects is immediate, the director plays
  it before `fire` returns, outside the queue.

Amended by `a-lost-run-brings-home-three-kinds-and-an-abandoned-run-never-happened`:
nothing of an abandoned run is kept, so Obi's lines at home now say that the door is still open. The glow is the same, but with
an empty pantry it waits for the first visit with a known recipe.

## Consequences

- The abandon and the defeat onboarding have separate flags: the first defeat after an abandoned run plays all its lines
  and lights the cauldron again.
- Flag-only beats may run while another beat plays; they show nothing, so the order is not visible.
- With an empty book (too little gathered) the lines play, and the glow comes on the first visit with a known recipe.
- The debug end game and Jump to day need no change: they set the once flag of every save-scoped beat.
