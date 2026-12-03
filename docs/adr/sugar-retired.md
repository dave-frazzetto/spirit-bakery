---
type: Architecture Decision Record
title: Sugar retired
description: 'Sugar is removed from combat: GainSugarEffect, Combatant.sugar, the Sugar events and DamageEffect Sugar fields are gone, and the Sugar-era reward cards and the sugar_engine deck are deleted.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T19:25:04Z
status: stable
lifecycle: accepted
deciders: []
---

# Sugar retired

## Status

Accepted

## Context

Sugar was a witch resource gained by some cards and spent by others for bonus damage (SDD 11.1). PRD `dream-deck`
replaces the card set with three dream schools; none of them uses Sugar, and keeping it would leave a second,
unrelated economy in every rule and view.

## Decision

- Remove Sugar from the engine: `GainSugarEffect`, `Combatant.sugar`, `EffectContext.gain_sugar` / `spend_sugar`, the
  `SUGAR_GAINED` / `SUGAR_SPENT` events and the Sugar fields of `DamageEffect` and `PlayOutcomePreview`.
- Delete the Sugar-era reward cards (abyssal_eclair, caramel_snare, cinnamon_kick, dream_sugar_storm,
  feast_of_sweets, grandmothers_recipe, heart_tart, iced_bulwark, obis_lullaby, puffy_guard, spirit_swipe,
  spirit_whisk, sprinkle_sugar, sticky_sweep, sugar_rush, warm_bun) and `data/decks/sugar_engine.tres`. Pinch,
  Flour Shield and Rummage stay.
- No ADR is superseded: the earlier ADRs mention Sugar only as part of broader decisions.

## Consequences

- One resource less in combat (mana is the only economy); the view no longer shows a Sugar counter.
- Mentions of Sugar in older ADRs are historical.
- The card importer no longer knows Sugar keys.
