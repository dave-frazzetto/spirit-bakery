---
type: Product Requirements Document
title: Dreams card pool
description: 'The 17-card Dreams pool replaces every card (Moonlight, Moon-phase, Ethereal, 1-turn stacking statuses, hand of 3, depth reward rarity), then combat UI, archetype enemies and a bot-tuned encounter ramp, in four slices. Spec: SDDs/6_dreams_card_pool.md'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-13T11:30:12Z
status: stable
lifecycle: approved
owner: []
decisions:
  - statuses-last-until-the-end-of-their-owner-s-turn-and-stack
  - moonlight-is-a-witch-status-read-live-through-one-damage-pipeline
  - moonlight-also-adds-to-the-block-the-witch-gains
  - reward-pool-scans-data-cards-with-a-per-card-in-reward-pool-flag
  - sequence-entries-carry-a-chain-cost-and-one-live-cost-function
  - hand-of-three-discarded-every-turn-no-draw-cap
  - reward-rarity-by-map-depth-for-every-fight-and-the-shop
  - dreams-cards-authored-as-a-csv-in-data-cards-with-tokens-in-data-cards-tokens
  - enemy-on-death-effects-resolve-inside-handle-death-before-the-win-check
  - shield-charges-are-combatant-state-spent-per-hit-in-deal-damage
  - weak-and-frail-share-one-percentstatus-poison-ticks-at-the-end-of-the-witch-s-turn-ignoring-block
  - archetype-enemy-roster-and-a-hand-placed-encounter-ramp-by-node-level
  - enemy-numbers-are-tuned-with-a-greedy-route-sim-on-the-real-map-to-half-the-combat-nodes-cleared
---

> **Superseded in part (test branch slice-66):** the Moonlight currency rework (PRD `moonlight-currency`, ADR `moonlight-is-a-per-turn-currency-spent-through-a-spend-gate`) replaces the Moonlight rules below (the passive +1 damage and block, the multiplier cards, the once-paid Moon-phase and spenders, FR-7 / FR-9..FR-12, FR-21) and the card list. History is kept as written; the PRD is the current spec.

# Dreams card pool

## Status

Approved

## Problem

Every card is a placeholder and the combat rules around them do not teach a clear plan. The designer's SDD defines
the first real pool, the Dreams familiar, plus combat UI fixes, an archetype enemy roster and an encounter ramp.

## Approach

The full specification, every settled decision and the decision log are in `SDDs/6_dreams_card_pool.md` (FR-1..FR-34),
the authoritative source. Delivered in four slices, each merged before the next: (1) cards, rules, reward rarity;
(2) combat UI; (3) enemy roster and encounters; (4) bot tuning.

## Requirements

FR-1..FR-34 of `SDDs/6_dreams_card_pool.md`, "Detailed requirements".

### Slice 1 delivered

FR-1..FR-28 are in: the card wipe and the 17-card Dreams pool with the Sweet Dream token (FR-1..FR-5), the hand of 3 with
no draw cap (FR-6), stacking one-turn statuses, Weak and the attack-bonus trait (FR-7, FR-8, FR-20), Moonlight and its
effects (FR-9..FR-12, FR-14, FR-21..FR-23), live card text and cost display (FR-13), chain cost, Moon-phase, Ethereal,
Fits anywhere, R.E.M. and the Moonrise discount (FR-15..FR-19), card UI for them (FR-16, FR-19, FR-26), the story tips
(FR-27), reward rarity by map depth (FR-25; since ADR `obi-levels-trigger-card-offers` the offers come from Obi's level-ups, not from every won fight, with the same depth rarity) and the clone, planner and bot support (FR-28). Decisions are in the ADRs
listed in `decisions`.

### Slice 3 delivered

FR-31..FR-33 are in: the old roster is replaced by eight archetype enemies and the Brood Queen (glass cannon, crowd, two
dies-with-a-bang enemies, shielded, debuffer / DoT, support / shielded, tank / scaler), each action loop with 2-3
actions and at least one damaging or Poison action (FR-31). New mechanics (FR-32): on-death effects and splits capped at
4 living enemies with no bones for spawns, shield charges spent per hit, Poison ticking at the end of the witch's turn,
Frail sharing one percent status with Weak, block to allies for the Tank; the intent forecast, planner, bots, drag preview
and view state follow all of it. Encounters are hand-placed per map node and ramp by node level (FR-33); the Combat Test
and the sims default to `mite_pair`. All numbers are placeholders for slice 4. Decisions are in the ADRs listed in
`decisions`.

### Slice 4 delivered

FR-34 is in: a route sim (`tests/support/route_sim.gd`, CLI `run_route_sim.gd`) plays full runs on the real map with the greedy bot, the starter deck, Obi's Heart only, campfire heals and depth rewards (rarest pick and random pick on identical routes). Metric: share of combat nodes cleared along a route (boss included). Before: median 75% / mean 63.1% / boss win 0%. After tuning enemy HP and action numbers only: median 50% / mean 51.5% / boss win 0% (random pick: 50% / 51.7%; fresh seeds 1001-1200: 50% / 51.2%). The level 5 guard and the boss stay walls for the greedy bot (0% won), an open owner decision (SDD 6 decision 36). Cards, decks, settings, map and encounter composition are unchanged. Numbers and per-encounter table: `features/combat/README.md`. Decision: the ADR listed in `decisions`.

## Non-Goals

Nightmares familiar, Drowsy, Sleep and Charm payoff cards, Echo content, taunt, save migration.

## Success Metrics

The cards play cleanly in every encounter, `test_no_soft_lock` reaches the bakery for every seed, and the slice 4 sim
reports about 50% of the dungeon cleared on a first run (met: median 50%, mean 51.5%, rarest pick, 200 runs; no simulated first run beats the boss, see SDD 6 decision 36).
