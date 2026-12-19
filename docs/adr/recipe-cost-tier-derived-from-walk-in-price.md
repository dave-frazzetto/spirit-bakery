---
type: Architecture Decision Record
title: Recipe cost tier derived from walk-in price
description: A recipe's cost tier (low / mid / high) comes from its walk-in price and two BakerySettings thresholds; cafe guests only order recipes and drinks at or below the popularity tier.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-09T14:27:36Z
status: deprecated
lifecycle: superseded
superseded_by: popularity-only-scales-cafe-guests-it-never-gates-what-they-order
deciders: []
---

# Recipe cost tier derived from walk-in price

## Status

Superseded by popularity-only-scales-cafe-guests-it-never-gates-what-they-order

## Context

PRD `cafe-and-popularity` gates cafe guests by popularity: an expensive pastry is only ordered by guests once the shop
is popular. This must be readable for the player (low / mid / high price against low / mid / high popularity). A
per-recipe tier field could disagree with the price; a per-recipe minimum popularity was rejected because recipes have
no popularity of their own.

## Decision

- A recipe's cost tier is derived, never stored: `walk_in_price` below `BakerySettings.cost_tier_mid_from` is low,
  below `cost_tier_high_from` is mid, else high. Drinks use the same thresholds on their price.
- Popularity has the same three tiers through `BakerySettings` thresholds.
- A guest only requests items whose cost tier is at or below the current popularity tier. Daily orders are not gated.
- Prices are spread so the tiers read clearly (low 2-3, mid 6-7, high 12), with order prices kept above walk-in
  prices.
- `RecipeData.popularity` (the walk-in pick weight) is renamed `demand_weight` to keep "popularity" for the shop score.

## Consequences

- Retuning a price can move a recipe to another tier; that is intended (one source of truth).
- The spell book and HUD show the tiers (coin pips, popularity tier word).
