---
type: Architecture Decision Record
title: Moonlight locks from the top of a meter of 6 and spenders cost 1 3 6 by card cost
description: What a spender paid locks the TOP of the Moonlight meter as a lower ceiling, the cap is 6, and a Spend or Moon-phase card asks 1 / 3 / 6 Moonlight for card cost 0-1 / 2 / 3 by default (a card may be priced by hand); the 6 spenders are retuned as big rewards; amends the cap and the drawing of the reserve-meter ADR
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

Amended 2026-12-26 (Trello card 124, owner decision): 1 / 3 / 6 is the DEFAULT price, not a rule every card follows.
See "Amendment" below; it replaces what the Decision says about every card asking that price and about hexed spenders.

Amended 2026-12-30 (Trello cards 169 and 170, owner decision): Counting Sheep, its hexed version and Goodnight Kiss are
back at the default price of 1, with new effects. See "Amendment 2026-12-30".

> Amended 2026-12-27 by ADR `obi-s-moonstruck-star-raises-the-moonlight-cap-per-fight-through-witchpassives`: Obi's
> star raises the cap to 8 / 9 / 10 for a fight; the setting stays 6, and with the star one Spend 6 no longer fills the ceiling.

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

## Amendment 2026-12-26: the price by card cost is a default

- A card is priced 1 / 3 / 6 by its cost unless it is set by hand in its own `.tres`. There is no flag that marks such a
  card: the gate's `cost` is the only source.
- `test_combat_data` checks only that every price (Spend clause or Moon-phase link) is at least 1 and fits the meter.
- The first hand-set prices are Counting Sheep, its hexed version and Goodnight Kiss, at 2 (all cost 1). Goodnight Kiss
  deals 6 again instead of 5.
- A price the default cannot give is not reached by a clean chain alone: a cost 1 card played second sees 1 Moonlight, so
  paying 2 needs Moonlight kept through a break, a longer chain through link cards, or another source.

Rejected: an exported exception flag on the spend gate (one more field for something the test does not need to know), and
changing the formula for cost 1 (it would reprice cards the owner did not name).

Consequence: an accidental price is no longer caught by a test; the Card Lab and review are where it is seen.

## Amendment 2026-12-30: the three hand-set prices are gone

- Counting Sheep draws 1 card, and 1 more when it spends 1 Moonlight. Its hexed version draws 2, and 1 more for the same price.
- Goodnight Kiss deals 3 damage. When it spends 1 Moonlight, its damage grows by 3 after each time the card resolves, with no
  maximum: 3, 6, 9... along the replays (`DamageEffect.paid_growth`, which replaces `doubles_on_replay`). The count belongs
  to the played card in the sequence, and the sequence always ends with the turn, so the next turn starts again from 3.
- Both always do something: unpaid, only the extra part is missing.
- A price may still be set by hand; no card named in the first amendment uses it now.

Rejected: counting per copy of the card for the whole turn, also through a break and a redraw. Copies of a card are one shared
resource, so it would need a new identity per copy for a case that hardly happens.
