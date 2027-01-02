---
type: Architecture Decision Record
title: Familiar stars cost Obols
description: Star charts are paid in Obols again (StarChartData.currency is optional, null = Obols; an ingredient currency stays possible); substance is only for recipes; Obi's Heart still unlocks sacrificing.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-14T09:52:21Z
status: stable
lifecycle: accepted
deciders: []
---

# Familiar stars cost Obols

## Status

Accepted. Supersedes the currency part of `substance-lights-the-familiar-stars` (the rest of it, Obi's Heart unlocking
sacrifice through `WitchPassives.sacrifice_unlocked`, still stands). Partly superseded by
`familiar-stars-are-a-capped-point-currency-bought-with-obols`: Obols now buy stars (a point currency) instead of lighting
each star, and the ingredient currency option is gone.

## Context

Playtest feedback (13/12): paying for stars in substance made the chart compete with the Substance Souffle and
hid the star prices away from the Obol counter the player already watches. Stars should cost Obols again.

## Decision

- `StarChartData.currency` is optional. Null (the default, Obi's chart) means Obols; setting an `IngredientData` keeps
  the ingredient path (stars paid from the pantry, set-aside reservations honoured).
- `StarChart.held` reads `GameState.obols`, `StarChart.light` spends it with `GameState.add_obols(-cost)` when the
  currency is null. The verdict reads "Not enough Obols"; a reservation only applies to an ingredient currency.
- The star costs return to the original Obol values (Obi's Heart 15 up to 75 for the last Moon and Frost stars).
- `StarChartView` shows the Obol balance with the `CoinIcon` and follows `EventBus.obols_changed`.
- Substance stays the non-spoiling abyss drop, now used only by recipes.

> Amended 2027-01-02 by ADR `every-monster-drops-its-own-ingredient-and-substance-is-no-longer-an-item`: Substance is no item any more, so recipes do not use it
> either. Stars still cost Obols.

## Consequences

Obols now fund both upgrades and stars, so the player trades one against the other. Substance has no sink but recipes.
A future familiar can still be paid in an ingredient by data only. Costs are placeholder data to tune with play.
