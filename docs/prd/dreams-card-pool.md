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
  - sequence-entries-carry-a-chain-cost-and-one-live-cost-function
  - hand-of-three-discarded-every-turn-no-draw-cap
  - reward-rarity-by-map-depth-for-every-fight-and-the-shop
  - dreams-cards-authored-as-a-csv-in-data-cards-with-tokens-in-data-cards-tokens
---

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
(FR-27), reward rarity by map depth (FR-25) and the clone, planner and bot support (FR-28). Decisions are in the ADRs
listed in `decisions`.

## Non-Goals

Nightmares familiar, Drowsy, Sleep and Charm payoff cards, Echo content, taunt, save migration.

## Success Metrics

The cards play cleanly in every encounter, `test_no_soft_lock` reaches the bakery for every seed, and the slice 4 sim
reports about 50% of the dungeon cleared on a first run.
