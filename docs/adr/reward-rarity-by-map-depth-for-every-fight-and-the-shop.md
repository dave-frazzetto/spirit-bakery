---
type: Architecture Decision Record
title: Reward rarity by map depth for every fight and the shop
description: Every won fight and the bone shop roll card rarity from the map node's level with a capped per-level curve in RewardPool; the guard tier is removed (SDD 6 FR-25).
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-13T12:49:16Z
status: deprecated
lifecycle: superseded
superseded_by: obi-levels-trigger-card-offers
deciders: []
---

# Reward rarity by map depth for every fight and the shop

## Status

Superseded by `obi-levels-trigger-card-offers` (offers now come from Obi's level-ups; the rarity rule stays).

## Context

Rewards had a normal tier and a guard tier (`guard_rare_*`) picked by the kind of fight, and the shop had its own `rare_chance` (see [substance-as-a-non-spoiling-ingredient-and-rewards-by-tier](substance-as-a-non-spoiling-ingredient-and-rewards-by-tier.md)). The Dreams pool wants rarer cards deeper in the map regardless of fight type (PRD `dreams-card-pool`, SDD `SDDs/6_dreams_card_pool.md`, FR-25).

## Decision

- `RewardPool` holds a depth curve: `uncommon_per_level` and `uncommon_cap` (chance per level above the first), `rare_per_level` and `rare_cap` (per level above the second); common takes the rest. `RewardGenerator.rarity_chances(level)` returns them (rare first, the sum kept at 1 at most).
- `RewardGenerator.generate_offer(level, rng, size = -1)` rolls each slot independently, falls back down then up when a bucket is empty, never repeats a card, never offers tokens, and shuffles at the end. `level` is `MapNodeData.level` (the first node is 1). `DungeonRun._offer_reward` passes the depth for every won fight; `ShopSession` takes its node's level and draws `stock_size` cards the same way.
- `RewardGenerator.Tier`, `generate()`, `guard_rare_chance()`, the `guard_*` fields, `rare_offer_chance`, the rarity weights and `ShopSettings.rare_chance` are removed.
- The school affinity of [reward-offers-lean-toward-the-decks-dream-schools](reward-offers-lean-toward-the-decks-dream-schools.md) stays in the code (`school_weight_per_card`) but has no effect while every card is Dreams.

## Consequences

- Replaces the guard tier; difficulty of the fight no longer changes the reward rarity, depth does.
- The balance sims draw offers with the same function and pick by policy `rarest|random|first`.
- Tests build their own pools and set the four curve fields; no test pins `data/` numbers.
