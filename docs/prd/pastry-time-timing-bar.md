---
type: Product Requirements Document
title: Pastry Time timing bar
description: Pastry Time as one quick timing bar per plan slot over the cauldron (recipe icon, name, N of M, ingredients dropping in), Perfect/Good bonuses per slot, jinxed pastries as their own stack with a shared purple-smoke overlay, the cafe's 70/30 hate/love roll, per-slot results rows
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T21:07:19Z
status: draft
lifecycle: draft
owner: []
decisions: [pastry-time-is-one-timing-bar-per-plan-slot-with-a-hand-made-bar-per-recipe]
---

# Pastry Time timing bar

## Status

> 2026-12-25: the timing bar (FR-1 to FR-9, the bonuses, fast forward) is superseded by PRD `pastry-time-heat-and-stir`
> (ADR `pastry-time-is-a-two-gauge-hold-per-plan-slot-baked-or-jinxed-with-no-clock`), and the jinx smoke and wisp are red
> (ADR `red-marks-the-parasite-and-danger-green-is-the-brew-purple-and-white-are-the-witch-s`). The jinxed pastry and cafe rules (FR-10, FR-12, FR-13) stay valid.

Draft (implemented: the bars, per-slot results, jinxed stock, the cafe's roll and the jinxed stack shown apart in
the cafe). Source: Trello card "Improve how the pastry time (night shift rhythm game)
works" (SDD `11_pastry_time_timing_bar`). Supersedes the rhythm game of PRD `night-shift` (FR on the song, chart,
calibration, baking meter and shift grade).

## Problem

Players said Pastry Time felt like an easier copy of another game's cooking minigame, and a full song was a long
detour that had nothing to do with what was being baked.

## Approach

One quick timing bar per filled plan slot (PRD `bake-plan-slots`), in slot order, over a big cauldron. Each recipe
has its own hand-made bar, so cheap recipes are calm and expensive ones tight and wild. One press per bar; the zone it
lands on scores that slot. A red zone right past the Good zone jinxes the slot's pastries.

## Requirements

- FR-1: One bar per filled plan slot, in slot order; the header shows the recipe's icon, name and "N of M".
- FR-2: A pointer sweeps back and forth; one press (space, left click, or a tap anywhere in touch mode, never on the
  fast forward or menu buttons) stops it. No retry. A press while the result pops is swallowed.
- FR-3: Zones, left to right, always: normal, Good, Perfect, Good, Jinxed (red), normal. Edges come from
  `TimingBarData` (`sweet_spot`, `perfect_width`, `good_width` per side, `jinx_width`), cut at the bar's ends. On the
  return sweep the pointer meets red before the right Good zone.
- FR-4: Each recipe's bar is data (`RecipeData.timing_bar`): sweet spot, widths, `sweep_seconds` (one way) and
  `motion` (STEADY, FAST_SLOW_FAST, SURGES with `surges` pauses, SLOW_THEN_FAST; `motion_strength`). The movement is
  never random; the pointer is a pure function of the bar's elapsed seconds (`TimingBar.pointer_at`), counted only
  while the tree runs, so the game menu's pause stops it.
- FR-5: No press after `PastryTimeSettings.max_sweeps` (3) one-way sweeps: the slot is normal. Fast forward (button
  or F) resolves every slot left as normal.
- FR-6: Per slot: normal = the planned pastries; Good = + max(1, round(count x `good_bonus`)) (25%); Perfect = +
  max(1, round(count x `perfect_bonus`)) (50%); Jinxed = the planned pastries, no bonus, all jinxed. Bakery upgrade
  pastries (`extra_pastries_per_slot`) are added to every slot and are jinxed with a jinxed slot.
- FR-7: The recipe's ingredients drop into the cauldron with little puffs while the bar runs (decoration only, never
  over the bar). On the press the pastry jumps out with its count: gold bursts for Perfect, a smaller burst for Good, a
  plain puff for normal, purple smoke for Jinxed.
- FR-8: The night shift song plays as one plain loop (its two stems together); chart, calibration, the gated main
  theme and the miss sound are gone; the results jingles stay. Obi's intro is rewritten for the bar and plays once per
  save (flag `pastry_time_intro_seen`).
- FR-9: The results screen lists one row per slot: the pastry icon (a jinxed slot's icon wears the jinxed wisp), its
  zone, base + bonus (+ upgrade) = total; a note explains the jinxed pastries. The banner and the celebration follow
  the best zone of the night (Jinxed never counts).
- FR-10: Jinxed pastries are `GameState.jinxed_goods` (recipe id -> count), saved (a save without the key loads with
  none, no version bump), their own stack apart from `crafted_goods`, composted at bedtime like the others. The
  inventory shows them as their own entries.
- FR-11: Jinxed look: the pastry's own icon with one shared purple smoke overlay (`ItemIcon.jinxed`,
  `assets/art/ui/jinx_wisp.png` drawn by `tools/art/build_jinx_wisp.gd`), no art per pastry.
- FR-12: In the cafe, jinxed stock counts toward what guests may order. A jinxed pastry handed to a guest who asked
  for that pastry rolls once (seeded): `BakerySettings.jinx_hate_chance` (70%) the guest hates it (unpaid, the bubble
  fails, popularity drops like a wrong item, and the guest leaves at once: any other open bubble of it, a drink
  included, goes unserved and unpaid), otherwise the guest loves it (walk-in price x `jinx_love_price_multiplier`
  (2), no table bonus).
- FR-13: The player chooses which stack to serve: the counter tray shows a pastry's jinxed stack as its own slot,
  right after the normal one and wearing the wisp; the held-item badge wears the wisp while the witch carries a
  jinxed pastry; the display shelf draws jinxed pastries after the others with the wisp over them.

## Non-Goals

- Ingredients dropping on a beat as a count-in for the press.
- Bar shapes or cauldron animations per recipe.
- Tuning: zone sizes, speeds, movements, bonuses and the jinx odds are placeholders for the final balancing PR.

## Success Metrics

- A three-slot shift takes about 15 to 20 seconds.
- Playtesters can tell the recipes' bars apart and learn them.

## Open Questions

- If the return sweep meeting red first feels unfair, the pointer may travel one way only.
- "Expensive is harder" is not visible until the recipe UI shows prices again.
