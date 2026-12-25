---
type: Architecture Decision Record
title: Familiar stars are a capped point currency bought with Obols
description: Obols buy stars (a per-chart point currency, linear price base 20 + step 4 since the economy sim (was 10 + 5), capped at 60% of the chart's total ranks); stars are spent to light a node or add a rank (1..3); respec is free in the bakery; supersedes familiar-stars-cost-obols where it conflicts.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-15T19:33:25Z
status: stable
lifecycle: accepted
deciders: []
---

# Familiar stars are a capped point currency bought with Obols

## Status

Accepted. Supersedes `familiar-stars-cost-obols` where they conflict: Obols no longer light a star directly and
`StarChartData.currency` (the optional ingredient currency) is gone. Obi's Heart unlocking sacrifice (ADR
`substance-lights-the-familiar-stars`) still stands.

## Context

Lighting each star with a one-off Obol price made the chart a shopping list: every star could be bought in a few days and
nothing was ever a choice. The owner wants a build: a limited number of stars that can be spent on a chart that is bigger
than the budget, ranks per star, and a free respec to try another build.

## Decision

- Obols buy stars, a per-chart point currency. The n-th star bought costs `star_base_price + star_price_step * (n - 1)`
  (Obi: 10 + 5 per star), tunable on `StarChartData`. The price depends only on how many stars were bought ever
  (`GameState.familiar_stars_bought`), never on respec.
- Cap: the stars that can be bought are `floor(cap_fraction * total ranks)` (`cap_fraction` 0.6) where the total is the
  sum of `max_rank` over the root and the stars of revealed constellations; placeholder stars of unrevealed
  constellations do not count (`StarChartData.star_cap`).
- Spending one star (`StarChart.spend`) lights a node (rank 1) or adds a rank, up to `StarData.max_rank` (1..3). A node
  needs every star it requires at rank 1 or more. Every effect field of `StarData` is a value per rank, summed by
  `FamiliarModifiers.from_ranks` as value x rank. `StarData.cost` is removed.
- Respec is free and total (`StarChart.respec`): every spent star returns to the unspent pool. The book offers it as a
  two-press button, only in the bakery, never during a run.
- `GameState.familiar_stars` is `familiar id -> {star id -> rank}`, plus `familiar_stars_bought`; `SaveFile.SAVE_VERSION`
  is 2 and older saves are dropped (prototype, no migration). The save is validated: known star, rank within
  `max_rank`, no more stars spent than bought.
- The sequence-damage star effect (`sequence_damage_min_length` / `_multiplier`) is removed from `StarData` and
  `FamiliarModifiers` because no star uses it; the engine's `WitchPassives.sequence_damage` stays for later passives.
- Obi's Heart costs one star like any other (it is rank 1 of 1).

## Consequences

The Obol sink is open-ended but throttled by the rising price and the cap; stars become a build choice with a free
way to change it. The chart header shows unspent, bought and cap. A chart can no longer be paid in an ingredient. The
cap and prices are placeholder data to tune with play.

> Amended 2026-12-25 by ADR `the-bakery-economy-is-tuned-by-a-day-by-day-simulation-of-three-player-profiles`: Obi's stars cost 20 + 4 per star bought (was 10 + 5):
> the first star costs 20 Obols (Trello target), and the step makes a good player's Obols buy about the stars the combat
> balance assumed by day 6-8 (`data/balance/day_progress.tres`).
