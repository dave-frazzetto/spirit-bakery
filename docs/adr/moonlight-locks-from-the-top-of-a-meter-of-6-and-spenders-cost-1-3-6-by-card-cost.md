---
type: Architecture Decision Record
title: Moonlight locks from the top of a meter of 6 and spenders cost 1 3 6 by card cost
description: What a spender paid locks the TOP of the Moonlight meter as a lower ceiling, the cap is 6, and every Spend and Moon-phase card asks 1 / 3 / 6 Moonlight for card cost 0-1 / 2 / 3; the 6 spenders are retuned as big rewards; amends the cap and the drawing of the reserve-meter ADR
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-25T09:00:21Z
status: stable
lifecycle: accepted
deciders: []
---

# Moonlight locks from the top of a meter of 6 and spenders cost 1 3 6 by card cost

## Status

Accepted. Amends `moonlight-is-a-reserve-meter-with-locked-room-reset-on-every-break` (the cap of 10 and the locked zone
drawn at the bottom) and the card prices of PRD `new-moonlight-meter` FR-15 / FR-16. The payment, locking and break rules
stay as they are.

## Context

Two Trello cards (2026-12-25). Paying turned the bottom of the bar silver, which reads as "something is stored there";
what a payment does is lower how much the meter can hold. And the Moonlight costs (2, 3, 4, 5, 6, 9) followed no rule, so
a player could not guess what a card asks or when a chain can pay for it.

## Decision

- The locked zone hangs from the top of the bar, a ceiling that comes down with each payment; free Moonlight always
  fills from the bottom. Rules and events are unchanged, only `MoonlightMeter` draws it differently.
- `CombatSettings.moonlight_cap` = 6, the starting cap (a later upgrade may raise it: it stays one setting).
- A card that uses Moonlight asks `CardData.moonlight_price(cost)` = cost x (cost + 1) / 2, at least 1: 1 for cost 0-1,
  3 for cost 2, 6 for cost 3. That is exactly what a clean chain from 0 has made when the card is played. It holds for
  Spend clauses and Moon-phase links, hexed and inactive cards too (`test_combat_data` checks it). So a hexed spender is
  better by its effect, never by a cheaper price.
- Cards that asked 5 or more at cost 2 went one of two ways: the strongest became cost 3 / Spend 6 (Beauty Sleep,
  Eclipse, Full Moon), the others stay at cost 2, ask 3 and pay a little less.
- The Spend 6 cards take the whole meter, so they pay a big reward: Rude Awakening 14 per card, Pillow Avalanche 2 damage
  per block, Masquerade 4 Craving, Slumber Party 4 (+6) per enemy, Beauty Sleep 10 (+20) block, Eclipse 6 damage and the
  halving, Full Moon two replays.
- A cauldron merge keeps the SUM of its halves' costs, at most the cap: pricing it by its mana cost would make a cheap
  spender worse for being merged.

Rejected: keeping every card's mana cost and only cutting effects (halving health for 3 Moonlight, every turn).

## Consequences

- One Spend 6 fills the ceiling completely: no Moonlight is gained until the sequence breaks or the turn ends.
- Numbers were set with the Card Lab score only; no route or combat sim retune was run.
