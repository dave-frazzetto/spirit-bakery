---
type: Architecture Decision Record
title: Shops never stand on the first middle level of the map
description: MapGenerationSettings.shop_from_level (3) keeps the shop off level 2, the two rooms right after the start; the generator forbids it there and the map check rejects it
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T19:00:00Z
status: stable
lifecycle: accepted
deciders: []
---

# Shops never stand on the first middle level of the map

## Status

Accepted. Extends `dungeon-maps-are-generated-from-the-run-seed`.

## Context

The edge now splits into two rooms (`the-abyss-edge-has-two-doors-behind-its-one-guard`). A shop there is the first thing a
player sees after the opening fight, with almost no bones to spend, so the first choice of route should not offer one.

## Decision

- `MapGenerationSettings.shop_from_level` is the first level a shop may stand on; the shipped value is 3, so level 2 (the two
  rooms after the start) never holds a shop. The generator adds the levels before it to the kinds a node may not hold
  (`_forbidden`), and `MapCheck` reports a shop on an earlier level. The default in the script (2) means no limit.
- It joins the settings fingerprint, and `GENERATOR_VERSION` goes to 3, so a saved run built under the old rules is dropped
  instead of rebuilding a different map.

## Consequences

- Level 2 holds two of the cauldron, campfire and altar (siblings still differ), so every first choice is between two perks
  of different kinds.
- The final room keeps its own shop, and the one-shop-per-route cap is unchanged.
