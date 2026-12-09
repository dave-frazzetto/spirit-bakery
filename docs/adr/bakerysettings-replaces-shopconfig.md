---
type: Architecture Decision Record
title: BakerySettings replaces ShopConfig
description: Every cafe, popularity and espresso tunable lives in one BakerySettings resource (data/bakery/bakery_settings.tres); ShopConfig is deleted; drinks are DrinkData files in data/drinks.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-09T14:27:36Z
status: stable
lifecycle: accepted
deciders: []
---

# BakerySettings replaces ShopConfig

## Status

Accepted

## Context

The SDD asks for one designer-editable settings resource for popularity, sessions, patience clocks, bonuses and drink
prices. `ShopConfig` already holds the shop's pacing, but after PRD `cafe-and-popularity` removes the fixed walk-in
count only `seconds_per_customer` would be left, and it is replaced by a popularity-scaled arrival interval.

## Decision

- `BakerySettings` (`core/data_types/bakery_settings.gd`, `data/bakery/bakery_settings.tres`) holds every tunable of
  the cafe, popularity and espresso: popularity start and clamp, win and fail factor, tier thresholds (popularity and
  recipe cost), table bonus, patience clocks, eating time, guests per session and arrival interval at low and high
  popularity, guest mix weights, happy bonus, espresso targets. It is read through `DayCycle.bakery_settings()` with a
  test override.
- `ShopConfig` and `data/bakery/shop_config.tres` are deleted.
- Drinks are content, not settings: `DrinkData` resources, one `.tres` per drink in `data/drinks/`, listed in
  `data/drinks/drink_menu.tres`; each carries its own price and the upgrade that unlocks it.

## Consequences

- One file to tune the whole feature in the Inspector; no gameplay script hardcodes these numbers.
- A new drink is a new `.tres` plus a line in the menu.
