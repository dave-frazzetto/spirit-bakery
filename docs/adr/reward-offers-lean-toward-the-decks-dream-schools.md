---
type: Architecture Decision Record
title: Reward offers lean toward the deck's dream schools
description: RewardGenerator takes the deck and multiplies a card's pick weight by 1 + RewardPool.school_weight_per_card per deck card of the same dream school, so a build can come together in a short run.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T19:25:04Z
status: stable
lifecycle: accepted
deciders: []
---

# Reward offers lean toward the deck's dream schools

## Status

Amended by [reward-rarity-by-map-depth-for-every-fight-and-the-shop](reward-rarity-by-map-depth-for-every-fight-and-the-shop.md) and [dreams-cards-authored-as-a-csv-in-data-cards-with-tokens-in-data-cards-tokens](dreams-cards-authored-as-a-csv-in-data-cards-with-tokens-in-data-cards-tokens.md): the school weight stays but has no effect while every card is Dreams.


Accepted

## Context

PRD `dream-deck` builds around three dream schools. A run is short (a handful of rewards), so with uniform offers a
build rarely comes together. Rewards come from `RewardGenerator` with rarity weights in `RewardPool`
(`substance-as-a-non-spoiling-ingredient-and-rewards-by-tier`).

## Decision

- `RewardGenerator` takes the player's deck (`RewardGenerator.new(pool, deck)`) and counts its cards per
  `CardData.School` (NONE is not counted).
- A card's pick weight is its rarity weight times `1 + RewardPool.school_weight_per_card * cards of its school in
  the deck` (default 0.5). Guard slots, which pick within one rarity, use the affinity factor alone.
- Junk cards (Spore) are not in the reward pool.

## Consequences

- Offers lean toward the schools the player already picked, while other schools still appear.
- Designers tune the pull with one number in the reward pool resource.
- Offers now depend on the deck, so seeded tests that expect specific offers derive them from the deck they pass.
