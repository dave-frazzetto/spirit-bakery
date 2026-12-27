---
type: Architecture Decision Record
title: Obi's star effects are per-rank StarData fields summed into WitchPassives; per-run state lives in the saved RunState
description: Every Lantern star effect is a per-rank field on StarData summed by FamiliarModifiers; fight effects reach the engine through WitchPassives (Paw and Second Wind state lives in the engine, Second Wind and rerolls spent are saved in the run), run effects are read from RunState.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-15T19:51:16Z
status: stable
lifecycle: accepted
deciders: []
---

# Obi's star effects are per-rank StarData fields summed into WitchPassives; per-run state lives in the saved RunState

## Status

Accepted. Builds on `familiar-star-charts-as-data-and-witch-passives-through-the-combat-request` and
`familiar-stars-are-a-capped-point-currency-bought-with-obols`.

> Amended 2026-12-27 by ADR `obi-s-moonstruck-star-raises-the-moonlight-cap-per-fight-through-witchpassives`: the star
> `might_desperation` (now "Moonstruck") raises the Moonlight cap instead of low-health damage, with a value per rank that is
> not linear, like Second Wind. The low-health fields stay unused.

## Context

The second half of The Lantern adds effects that touch very different places: the fight engine (percent damage, Moonlight,
a free card, a second chance), the dungeon run (bones, gathering, rerolls) and the card offers. They must stay designer
data, work with the strict run save, and keep previews, the "Damage now" tooltip and the auto end turn in agreement.

## Decision

- Every effect is a per-rank field of `StarData` (summed by `FamiliarModifiers`, value x rank; Second Wind is the one
  star whose value is not linear: a base percent plus a step per extra rank). Text lines are built from the fields, in percentages.
- Fight effects reach the engine through `WitchPassives` (`CombatRequest.witch_passives`). Damage percents (Desperation,
  Shellbreaker) are added into one factor inside `DamageCalc.hit`, the single damage pipeline, so the drag preview, which
  runs on an engine clone, and every real hit agree; `CombatEngine.damage_notes` feeds the "Damage now" tooltip.
- State that changes during a fight lives on the engine and is copied by `clone()`: `paw_charges`, `paw_armed`,
  `second_wind_used`. The shared `WitchPassives` object is never mutated. Obi's Paw is an engine command (`arm_paw` /
  `disarm_paw`); `live_cost` returns 0 while armed, so every affordability check (play, preview, auto end turn) agrees,
  and an unused charge keeps the turn open. Second Wind hooks `handle_death` for the witch (every lethal path) and the
  result carries `second_wind_used`.
- State that spans the run lives in `RunState` and is saved with it (`rerolls_used`, `second_wind_used`;
  `SaveFile.SAVE_VERSION` 3): Keen Eye rerolls are one shared count for the Obi level-up offers and the bone shop stock;
  Bone Hoard and Lucky Basket are read when bones are won and a spot is pressed.

## Consequences

- A new effect is a field, a line in `effect_text`, a sum in `FamiliarModifiers` and (for fights) a field in `WitchPassives`.
- Bots and sims never arm the Paw; a turn they cannot play is ended with End Turn as before.
- A save taken during a fight restarts it from the fight-start checkpoint, so Second Wind and the Paw reset with the fight.
- Lucky Basket adds to the first ingredient of the pressed spot (per press, not per spot).
