---
type: Architecture Decision Record
title: Miniboss rooms replace plain combat rooms and pay a rare pick
description: Every generated middle node is a perk or the miniboss; the miniboss room is the old combat room plus a den section holding one hard optional fight picked from the encounter ramp, and winning it owes one pick of three rare cards kept in the saved run
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T09:00:00Z
status: stable
lifecycle: accepted
deciders: []
---

# Miniboss rooms replace plain combat rooms and pay a rare pick

## Status

Accepted. Extends `dungeon-maps-are-generated-from-the-run-seed` and
`the-final-room-is-stitched-around-one-boss-section-only-the-final-node-may-hold` (PRD `miniboss-rooms`).

## Context

A plain combat room offered fights and gathering and nothing to choose for. The perk rooms already are large combat rooms with a
hidden feature chamber; the same shape gives the player a deliberate risk: a room whose extra reward is a hard fight.

## Decision

- `MapNodeData.Kind.MINIBOSS` is appended to the kinds (stored numbers do not shift). The kind `COMBAT` is renamed `START` (same stored number): it is the hand-made edge only, and no code treats it as a kind of room that exists elsewhere.
  `is_perk()` names the four feature kinds, `is_miniboss()` the new one.
- The map generator no longer rolls combat or a perk share. It places the campfire cover, then the miniboss rooms (`miniboss_count`
  and an extra chance, on `miniboss_levels`, never beside or level with another of their kind), then rolls every other node among
  the four perk kinds by weight under the sibling, neighbour and shop rules. A node with no kind left fails the seed.
- A miniboss room is stitched with the combat room's table (now the MINIBOSS scenario of `generation_settings.tres`) and one extra
  leg that ends in a den section (role `miniboss`, one socket, the `Miniboss` enemy with role `MINIBOSS`). Only a miniboss room
  sees a den, as only the final room sees a boss hall; the section linter and the plan check enforce it both ways.
- The den's encounter is a pick of the ramp's `as_miniboss` entries for the room's level (`EncounterRamp.pick_miniboss`), which are
  neither guards nor optional fights. The assembler gives it to the den's enemy.
- Beating a `MINIBOSS` enemy adds one owed rare pick to the run (`RunState.rare_offers_pending`, saved as `rare_offers_pending`;
  `SAVE_VERSION` 9). `DungeonRun` opens the picks after the level offers, all three cards forced to the rare tier (a rarity the
  pool lacks falls back down the usual chain), with the headline "MINIBOSS SLAIN!". Bones and substance are those of any fight.

> Amended 2027-01-02 by ADR `every-monster-drops-its-own-ingredient-and-substance-is-no-longer-an-item`: a miniboss pays the drops of its
> monsters instead of Substance.

## Consequences

- Every route passes five rooms with a perk or a miniboss, so heals, shops and cauldrons are more frequent than before; the
  kind weights and the enemy numbers need a route sim pass.
- The map settings lose `combat_recipe` and the rows' `perk_share`; the room settings lose the "combat table as the fallback of
  every kind" rule: a kind without a scenario has no table.
- A miniboss is not a boss: the pentagram and the run end stay with the boss section.
