---
type: Product Requirements Document
title: Night shift
description: 'Bakery night shift slice: plan recipe batches in 8 night slots, play one Pastry Time rhythm game whose grade adds bonus pastries, leftovers spoil to compost, one shift per dungeon run.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-01T13:10:44Z
status: stable
lifecycle: approved
owner: []
decisions:
  - night-shift-planning-slots-reservation-and-spoilage
  - pastry-time-beat-clock-and-shared-juice
  - night-shift-song-pipeline-stems-and-gated-theme
---

# Night shift

## Status

Approved

> 2026-12-24: the plan's night time slots, batches, yields, rune ring and "bake more?" confirm are replaced by recipe
> slots with pastry counts (PRD `bake-plan-slots`, ADR `the-bake-plan-is-recipe-slots-with-counts`).
>
> 2026-12-24: Pastry Time is no longer a rhythm game: the song, chart, calibration, baking meter and shift grade are
> replaced by one timing bar per plan slot with jinxed pastries (PRD `pastry-time-timing-bar`, ADR
> `pastry-time-is-one-timing-bar-per-plan-slot-with-a-hand-made-bar-per-recipe`).

> 2026-12-25: the timing bar is replaced by a two gauge bake per plan slot, baked or jinxed, with no bonus pastries (PRD
> `pastry-time-heat-and-stir`, ADR `pastry-time-is-a-two-gauge-hold-per-plan-slot-baked-or-jinxed-with-no-clock`).

## Problem

Crafting at the bakery table was an instant "pick a recipe, press Craft" with no choice and no play. The Night
Shift slice (spec: `SDDs/3_rhythm_game/Bakery Night Shift Spec (SDD).md`) turns it into a night loop: a limited
budget of night slots forces choices about what to bake, one short rhythm game decides a yield bonus, and spoilage
makes every dungeon run the source of the next shift's ingredients.

## Approach

The table opens a planning panel (night clock with 8 slots, recipe rows with slot cost, ingredients and base yield).
Pastry Time routes to the `pastry_time` scene (title, Obi's line, two warm-up bars that calibrate the player's timing,
then the scored song); the final baking meter gives the grade and `shift_results` reveals the pastries, celebrates,
consumes the plan, spoils the leftovers into the compost bin and locks the table until the next dungeon run. Obi's
first-time tour explains the panel. Details and acceptance criteria per part are in SDD sections 11 to 17.

## Requirements

- Planning (SDD 11): a night of `NightConfig.total_slots` (8) slots; recipe batches (repeatable) cost `slot_cost`
  (2 to total) and reserve their ingredients; recipes that do not fit the remaining slots or ingredients are greyed
  with the reason; drag, double click and X edit the plan; Pastry Time is disabled with an empty plan and asks for
  confirmation while something could still be added (16.3).
- One standard rhythm game per shift, the same whatever the plan (11.8d): calibration bars, converging lines meeting
  the cauldron (a static, drawn-once cauldron with no animation, so nothing lags the beat: it only pops its scale on a hit and wobbles on a miss) on each chart note, hit window +/- `hit_window_ms`, a baking meter that fills on hits and drops on
  misses; pause on Esc or focus loss with a beat-timed count-in on resume; quitting drops the plan and consumes
  nothing (16.4).
- The main theme stem plays only while the player hits; a miss mutes it until the next note and plays a muffled
  wrong note (designer addition).
- Grade from the final meter: Miss (base yield), Good (+15%), Perfect (+30%) on every batch, rounded, at least +1
  (6, 14.4).
- Results (14): banner, per-recipe lines base + bonus = total, compost note, confetti and fireworks with a jingle on
  Good / Perfect, skippable reveal, Continue back to the bakery.
- On results: the plan's ingredients are consumed once, pastries added, every leftover ingredient moves to the
  compost bin (view only), the table locks until a dungeon run ends, won or lost (11.8b).
- Data only: slots, slot costs, yields, bonuses, thresholds, timing windows, meter steps, song, chart, tour steps and
  effects are Resources under `data/night_shift/` and `data/recipes/`; the song and chart are rebuilt by
  `tools/music/build_song.py` with no code change (13).

## Non-Goals

- Selling, gold, customers or any use for baked goods.
- Difficulty modes, unlockable songs, a chart editor, any use for the compost bin, a debug test scene for this slice.
- A real 2.5D kitchen; final art and final music (placeholders are fine).

## Success Metrics

- A designer plays a full shift by hand (plan, rhythm game, results, spoilage) and every SDD acceptance criterion
  holds; the playthrough test walks bakery > plan > Pastry Time > results > bakery > dungeon run > unlocked.
- Yield, planner, judge, meter, gate and apply rules have unit tests on in-memory fixtures.
- Retuning slots, yields, bonuses or the song needs no code change.

## Open Questions

- Balance of meter fill/drop and the hit window after designer playtests (SDD 12.8).
- Whether the compost bin gets a use in a later slice.
