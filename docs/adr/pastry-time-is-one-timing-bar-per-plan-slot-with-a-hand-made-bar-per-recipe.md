---
type: Architecture Decision Record
title: Pastry Time is one timing bar per plan slot with a hand-made bar per recipe
description: 'Pastry Time stops being a rhythm game: one timing bar per filled plan slot (TimingBarData on each RecipeData: sweet spot, zone widths, sweep speed, motion), the pointer a pure function of elapsed seconds, one press per bar, zones normal/Good/Perfect/Good/Jinxed/normal scored per slot; a Jinxed slot''s pastries go to GameState.jinxed_goods (saved, own stack) and a cafe guest served one rolls 70% hate / 30% love (double price); the song plays as a plain loop; supersedes the beat clock and the gated-theme song pipeline'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T21:07:19Z
status: deprecated
lifecycle: superseded
superseded_by: pastry-time-is-a-two-gauge-hold-per-plan-slot-baked-or-jinxed-with-no-clock
deciders: []
---

# Pastry Time is one timing bar per plan slot with a hand-made bar per recipe

## Status

Superseded by `pastry-time-is-a-two-gauge-hold-per-plan-slot-baked-or-jinxed-with-no-clock` (the timing bar is gone; jinxed stock and its cafe roll stay as decided here). It superseded `pastry-time-beat-clock-and-shared-juice` (the beat clock; the shared juice in `core/ui/juice`
stays) and `night-shift-song-pipeline-stems-and-gated-theme` (the gated theme and the chart; the stems and jingles
stay).

## Context

The Trello card "Improve how the pastry time (night shift rhythm game) works" replaces the rhythm game with one quick
timing bar per plan entry, a hand-made bar per recipe and jinxed pastries (PRD `pastry-time-timing-bar`). The plan is
already recipe slots with counts (ADR `the-bake-plan-is-recipe-slots-with-counts`), whose results bridged one grade
over every slot until now.

## Decision

- Data: `TimingBarData` (core/data_types) on each `RecipeData.timing_bar` (inline sub-resource), with the zone order
  fixed in code and the edges derived from the sweet spot and widths; `PastryTimeSettings`
  (`data/night_shift/pastry_time_settings.tres`) replaces `RhythmBalance`: max sweeps, Good / Perfect bonus, scene and
  results timings, the song stems and the jingles. `SongData`, `ChartData`, `song.tres`, `chart.tres` and
  `rhythm_miss.wav` are deleted; `tools/music` writes them only with `--with-rhythm-data`.
- Rules: the node-free `TimingBar` (features/pastry_time/logic) computes the pointer as a pure function of the bar's
  elapsed seconds (a triangle wave whose sweep is remapped by a monotonic shape per motion, the return sweep retracing
  the outward path) and the zone a press lands on. The scene counts elapsed time in `_process`, so the game menu's tree
  pause stops it with no resume logic. `SongClock`, `RhythmJudge`, `RhythmTiming`, `Calibration`, `MelodyGate`,
  `BakingMeter`, `TickSound`, `ShiftGrading`, `NoteLanes` and `BakingMeterView` are deleted.
- `ShiftResult` holds one zone per slot (no grade, no meter); `YieldLine` carries its zone; `YieldCalculator` scores
  each slot on its own; `NightShift.apply` routes a jinxed slot's pastries (upgrade pastries included) to
  `GameState.jinxed_goods`.
- Jinxed stock is its own saved dictionary (not a flag per crafted good), so every reader of `crafted_goods` keeps
  working and only the places that must know about jinxed pastries read the new one. Old saves load with none: no
  `SAVE_VERSION` bump. `ShopCustomer.jinxed` (also optional on load) tells `DayCycle.record_shop_entry` which stack a
  served pastry leaves.
- `CafeSession` takes the jinxed stock as an extra optional argument; `pick_up(id, jinxed)`, `Item.jinxed`,
  `Event.jinxed`; the hate / love roll uses the session's seeded RNG; the odds and the love multiplier live in
  `BakerySettings`. `available()` counts both stacks.
- The input action `rhythm_press` is renamed `pastry_press` (space); a left click or a tap also presses.

## Consequences

- One tunable bar per recipe in the Inspector; the five first bars are placeholders.
- The cafe's tray shows a pastry's jinxed stack as its own slot (wisp on the icon), so the player chooses which stack
  to serve; the held badge and the display shelf wear the wisp too. A hated jinxed pastry sends its guest away at once,
  its other open bubbles unpaid.
- The final balancing PR tunes zone widths, speeds and motions (a timing-bar bot), the bonuses, and the jinx odds
  against popularity in the economy sim.
