---
type: Product Requirements Document
title: Pastry Time heat and stir
description: Pastry Time as one hold-two-gauges bake per plan slot (Heat by presses, Stir by circling), Baked or Jinxed, no clock, no bonus; a bake per recipe; red marks the jinx, the brew is green
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-25T15:43:01Z
status: draft
lifecycle: draft
owner: []
decisions: [pastry-time-is-a-two-gauge-hold-per-plan-slot-baked-or-jinxed-with-no-clock, red-marks-the-parasite-and-danger-green-is-the-brew-purple-and-white-are-the-witch-s]
---

# Pastry Time heat and stir

## Status

Draft (implemented). Source: SDD `SDDs/14_pastry_time_heat_and_stir.md`. Supersedes the timing bar parts of PRD
`pastry-time-timing-bar` (FR-1 to FR-9, FR-11's smoke colour); its jinxed pastry and cafe rules (FR-10, FR-12, FR-13)
stay.

## Problem

The sweeping pointer and a single press did not feel good to play, and Good / Perfect bonuses made the result hard to
read and to design around.

## Approach

Each filled plan slot (PRD `bake-plan-slots`) is one short bake at the cauldron where the player keeps two things steady
at once: a tap rhythm (Heat) and a circling motion (Stir).

## Requirements

- FR-1: One bake per filled plan slot, in slot order; the header shows the recipe's icon, name and "N of M", its
  ingredients drop into the cauldron once each (decoration only) and both gauges start at zero and go live when the last
  one has landed.
- FR-2: Heat and Stir run from 0 to 100 and sink all the time. Each has a zone and a jinx area, both with a
  start and an end; the jinx area may sit above or below the zone. Every other level is harmless: the ring drains there,
  nothing jinxes.
- FR-3: Space adds one notch of heat per press; holding it does nothing more. Stir rises with the turns made while the
  left mouse button, pressed on the cauldron, circles the pot's centre; either direction counts, movement close to the
  centre or straight across it does not, and turns are counted up to 4 per second, whatever the screen's or the pointer's
  rate. A click is no press.
- FR-4: Touch: a Fire pad bottom left (tap) and a Stir pad bottom right (circle it), each following its own finger, so
  both work at once; the cauldron and the gauges stay clear of the thumbs. The Stir pad counts the thumb's travel, not
  its angle (`PastryTimeSettings.stir_touch_circle_ratio`), so any movement stirs, with no dead centre; the mouse rule of
  FR-3 about the pot's centre does not apply, the cap of 4 turns per second does.
- FR-5: A ring around the cauldron fills only while both gauges are in their zones and takes the recipe's
  `charge_seconds`; otherwise it drains at `charge_drain_factor` (half) of that speed and never resets. Full = Baked.
- FR-6: While either gauge is in its jinx range a jinx meter builds, full after `jinx_grace_sec` (1 s), and clears
  `jinx_clear_factor` (twice) as fast with both out of it. Full = Jinxed, at once, whatever the ring showed.
- FR-7: Two outcomes only. Baked gives the slot's count; Jinxed gives the same count, all jinxed (their own stack).
  Upgrade pastries are added to either and are jinxed with a jinxed slot. No bonus pastries.
- FR-8: No clock, no timeout, no fast forward. An idle bake waits. The game menu pauses everything; "Abandon the
  shift" bakes and consumes nothing; a quit mid-shift never happened.
- FR-9: Each recipe's numbers are data (`RecipeData.bake`, `CauldronBakeData`): both zones, both jinx areas, the heat of one press, the
  stir of one turn, both sinking speeds and the ring's seconds; never random. A recipe without one uses
  `PastryTimeSettings.default_bake`. Limits (data test): one press / turn is smaller than its zone; holding needs at
  most 4 presses and 2.5 turns per second; each zone and each jinx area starts above 0, and the two never overlap (they may
  touch); the bake's `check` field warns in the Inspector. Every recipe is about as easy and
  as short as the Plain Bun (wide zones, slow sinking); they differ lightly, in where the zones sit and the ring.
- FR-10: Feedback is on the cauldron: the ring, a harder boil and a rising hum while it fills; a fire flare per press;
  the ladle follows the stirring; in the jinx range red bleeds into the green brew, red smoke rises, the gauge in trouble
  shakes and flashes red and a hiss plays; a jinxed batch turns the cauldron red with a sour note; a baked one flashes the ring.
- FR-11: The results screen lists one row per slot (icon, amount, Baked or Jinxed, a jinxed one with the red wisp).
  A shift with no jinxed slot celebrates (confetti, fireworks without red, jingle); with one it does not, and a
  "Red smoke" note explains the jinxed pastries.
- FR-12: Obi's first Pastry Time lines (and the touch variant) and the hints under the stage teach the two inputs.
- FR-13: Colours follow ADR `red-marks-the-parasite-and-danger-green-is-the-brew-purple-and-white-are-the-witch-s`. On each gauge the zone is green,
  the jinx range red, the rest dim and the marker white with a dark outline.

## Non-Goals

- Perfect, bonus pastries, or any grading beyond Baked and Jinxed.
- Controller mapping, and a left handed swap of the phone pads.
- Final art and sounds.
- Changes to the plan screen, the cafe rules for jinxed pastries, recipes or ingredients.

## Success Metrics

- No recipe is noticeably harder than the Plain Bun: in the bake sim jinx is near 0 for the okay and good players and
  at most low single digits for the struggling one (`docs/balance/economy.md`).
- A clean bake takes about 5 to 7 seconds, a three-slot shift about 15 to 20.
- On a phone in landscape both thumbs work at once and cover neither the cauldron nor the gauges.
- The economy sim still shows about 20 Obols for an okay first day (`docs/balance/economy.md`).

## Open Questions

- Guesses to confirm by play: the ring drains instead of resetting, one second of grace, gauges from zero each slot.
- Without a bonus, only the tuning pulls toward danger. If it feels flat, Perfect comes back as the next step.
- With bakes this easy a jinx is rare; whether it still matters in the cafe is to be judged by play.
