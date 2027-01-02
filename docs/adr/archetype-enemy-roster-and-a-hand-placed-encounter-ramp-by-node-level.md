---
type: Architecture Decision Record
title: Archetype enemy roster and a hand-placed encounter ramp by node level
description: Eight archetype enemies plus the Brood Queen, action loops of 2-3 actions with damage or Poison, encounters hand-placed per map node and ramped by level, invariant tests only, mite_pair as the Combat Test and sim default; numbers are slice 4 placeholders
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-13T14:31:11Z
status: stable
lifecycle: accepted
deciders: []
---

# Archetype enemy roster and a hand-placed encounter ramp by node level

## Status

Accepted

## Context

SDD `6_dreams_card_pool` FR-31 and FR-33: the old roster (one habit per enemy) is replaced by archetypes that each test one plan, arranged in encounters that grow with the map.

## Decision

- Every old enemy, action and encounter is deleted. Eight archetype enemies and the Brood Queen are authored: Strange Creature (glass cannon), Ember Mite (crowd), Brood Sac (dies with a bang, splits), Puffcap (dies with a bang, bursts), Shell Beetle (shielded), Hex Moth (debuffer / DoT), Lantern Wisp (support / shielded), Stone Husk (tank / scaler).
- Stable ids kept: `strange_creature` and encounter `abyss_edge` (story beats key on them), `brood_queen` with her spore actions (`data/cards/spore.tres`) and phase two at 50%, and `prologue_brood_queen`.
- Action rule: every loop (phase two too) has 2-3 actions and at least one direct damage or Poison. Crowd enemies use low numbers only; Tank gives block to allies (no taunt).
- Encounters stay hand-placed per node in `abyss_map.tscn`, ramped by node level: early nodes one or two enemies testing damage and protection, later three or four mixed archetypes with kill-order puzzles, optional fights on their node's tier, at most four enemies.
- Tests check invariants only (1-4 enemies, 2-3 actions per loop, a damaging action per loop, references resolve, on-death kills resolve cleanly), never data values. The first ramp fight, `mite_pair`, is the Combat Test and sim default.

> Amended 2026-12-30 by ADR `internal-names-match-player-facing-names-and-renamed-saved-ids-are-mapped-on-load`: the boss's files are
> `abyss_devourer`, its actions `devourer_*`; the prologue's monster is `abyss_devourer_prologue`.

> Amended 2027-01-02 by ADR `every-monster-drops-its-own-ingredient-and-substance-is-no-longer-an-item`: thirteen monsters. Puffcap,
> Hex Moth, Lantern Wisp, Shell Beetle, Stone Husk and Brood Sac became Walking Mushroom, Giant Bat, Floating Eye, Fluffy Armadillo,
> Giant Toad and Tentacle Spider with the same fights; encounters were renamed with them, the ramp is unchanged.

## Consequences

- All numbers are placeholders for the slice 4 bot tuning.
- Designers add an enemy or encounter by adding `.tres` files; the map scene decides where it appears.
- Stories that named old enemies would break; none did.

Related: PRD `dreams-card-pool`.

## Amendment (2026-12-29): the boss fights alone

The owner removed the two Ember Mites beside the Brood Queen (shown as the Abyss Devourer) and her Brood action, which
spawned one more. Her first loop now alternates Lay Spores and Crush; phase two is unchanged. This keeps the loop rule
(2-3 actions, one of them damaging). `SpawnEnemiesEffect` stays for the Brood Sac. The boss numbers measured before this
(`docs/balance`) were not re-measured.
