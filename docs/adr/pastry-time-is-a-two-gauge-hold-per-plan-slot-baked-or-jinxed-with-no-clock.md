---
type: Architecture Decision Record
title: Pastry Time is a two gauge hold per plan slot, baked or jinxed, with no clock
description: 'Each plan slot is one bake: hold Heat and Stir in the recipe''s zones until the ring fills, about a second in a jinx range jinxes the batch; node-free CauldronBake and StirTracker, CauldronBakeData per recipe; no timer, no fast forward, no bonus pastries'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-25T15:43:01Z
status: stable
lifecycle: accepted
deciders: []
---

# Pastry Time is a two gauge hold per plan slot, baked or jinxed, with no clock

## Status

Accepted. Supersedes `pastry-time-is-one-timing-bar-per-plan-slot-with-a-hand-made-bar-per-recipe`.

## Context

The timing bar (one sweeping pointer, one press) did not feel good to play, and its Good / Perfect bonuses made the
result hard to read and to balance (PRD `pastry-time-heat-and-stir`, SDD 14).

## Decision

- One bake per filled plan slot: two gauges (Heat by presses, Stir by circling) that always sink. Both in their zone
  fills a ring (it drains, never resets); either in its jinx range builds a jinx meter. Outcomes are Baked or Jinxed
  only. No clock and no fast forward.
- Data: `CauldronBakeData` (core/data_types) on each `RecipeData.bake`, replacing `TimingBarData`; the shared numbers
  (default bake, drain, grace, clear, stir radius and speed cap, feedback, sounds) in `PastryTimeSettings`.
- Each gauge's jinx area has its own start and end (`heat_jinx_start` / `_end`, `stir_jinx_start` / `_end`; amended
  2026-12-26, it was everything above the zone) and may sit above or below the zone, never overlapping it. Every other
  level is harmless. `CauldronBakeData` is a tool script so its read-only `check` field warns in the Inspector.
- Rules are node-free and deterministic: `CauldronBake.step(delta, presses, turns)` (sub-stepped, so a long frame gives
  what short ones do) and `StirTracker` (pointer positions to turns). The scene only feeds them, in `_process`, so the
  game menu's tree pause freezes the bake. Bots and tests play the same class.
- `ShiftResult` holds one jinxed flag per slot, `YieldLine` a `jinxed` flag; the jinxed stock and the cafe's rules are
  unchanged.
- Touch pads read `InputEventScreenTouch` / `Drag` by finger index themselves (a Button follows only the first finger),
  so both thumbs work at once.
- The cauldron's ring, boil, jinx mix and driven ladle are properties of the shared `core/ui` `Cauldron`.

## Consequences

- `TimingBar`, `TimingBarData`, `TimingBarView`, the bonuses and fast forward are deleted. No save change.
- A shift can no longer be skipped, so bake length is a tuning concern (ring seconds first).
- The only risk in a bake is the recipe's numbers: with no bonus nothing else pulls toward the jinx range.
- Fewer pastries per shift than with bonuses; the economy sim plays the real `CauldronBake` with `BakeBot` (ADR
  `the-bakery-economy-is-tuned-by-a-day-by-day-simulation-of-three-player-profiles`), so jinx rates come from the
  recipes' numbers.
