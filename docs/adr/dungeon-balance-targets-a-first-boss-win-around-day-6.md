---
type: Architecture Decision Record
title: Dungeon balance targets a first boss win around day 6 with Obi's stars per day
description: 'RouteSim takes a per-day star loadout (an Obols estimate), feeds wells and skips optionals below half health; stars carry the progression; target: day 1 clears about half the combat nodes, the boss falls in about a third of day-6 runs and half of day-7 runs'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T11:16:11Z
status: stable
lifecycle: accepted
deciders: []
---

# Dungeon balance targets a first boss win around day 6 with Obi's stars per day

## Status

Accepted

## Context

ADR `enemy-numbers-are-tuned-with-a-greedy-route-sim-on-the-real-map-to-half-the-combat-nodes-cleared` tuned enemies for one first run with Obi's Heart only. The prototype now needs a length: a typical player should beat the Brood Queen around day 6. Every run starts from the starter deck, so what carries from day to day is Obi's stars, bought with the Obols of the cafe. Measured on the old numbers, no star loadout up to day 8 ever beat the boss, and the stars moved the share of combat nodes cleared only from about 34% to 52%.

## Decision

`RouteSim` (`tests/support/route_sim.gd`) takes a star loadout: `day=N` uses `STARS_BY_DAY` (stars owned at the start of day N's run: 0, 1, 2, 4, 6, 8, 9, 10, from an estimate of a good player's Obols at star prices 10 + 5 per star) over `STAR_BUY_ORDER` (the Heart, then the defense and attack branches alternately, the healing star early); `stars=id:rank,...` sets one by hand, `none` locks sacrifice. The sim also feeds a node's sacrificial well before its guard when the heal is not wasted, and skips a planned optional fight below `optional_min_health` (half) of max health, as a careful player does.

Target, greedy bot, rarest pick, `optional=0.5`, 100 runs a day: day 1 (no star) clears about half the combat nodes; the boss falls in at most about 5% of runs up to day 5, about a third on day 6 and about half on day 7. The stars carry the progression (stronger per-rank effects); enemies keep their archetypes and lose the numbers that drained every run before level 5.

Measured at this decision: day 1 51% of combat nodes, boss win rate 0 / 0 / 0 / 1 / 6 / 36 / 56 / 56% on days 1-8 (about 40% of players have won by day 6, 74% by day 7).

## Consequences

- The Obols schedule is an assumption, not a rule: when the cafe economy changes, re-estimate `STARS_BY_DAY` and re-measure.
- `day=` and `stars=` make the yardstick reproducible for any later tuning; the default (no argument) is still Obi's Heart only.
- The human player is not the greedy bot: the numbers place the curve, playtests confirm it.
- Supersedes the target of `enemy-numbers-are-tuned-with-a-greedy-route-sim-on-the-real-map-to-half-the-combat-nodes-cleared`; its method (RouteSim on the real map) stays.
