---
type: Architecture Decision Record
title: The cafe shift is two hands, trays and a two-minute clock
description: The witch carries two items (right hand first) taken straight from one counter tray per pastry stack; one interaction at a table serves everything that fits, nothing that does not fit can be served; the session runs on a small two-minute clock driven by CafeSession.advance; the happy customers bonus is removed.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T22:08:25Z
status: stable
lifecycle: accepted
deciders: []
---

# The cafe shift is two hands, trays and a two-minute clock

## Status

Accepted. Refines [live-cafe-session-replaces-the-pre-resolved-shop-opening](live-cafe-session-replaces-the-pre-resolved-shop-opening.md)
(the live session stays; its serving rules, its end and its bonus change). Trello card "Revise how the café minigame
works (less drag-one-by-one)". Who sits and who stands is refined by
[guests-without-a-chair-buy-at-the-counter-from-the-familiar](guests-without-a-chair-buy-at-the-counter-from-the-familiar.md).

## Context

Player feedback: carrying pastries to every guest one at a time through a pop-up tray panel felt like going back and
forth, not like a minigame, and there was so much time that nothing was at stake. Earlier feedback asked for a cozy
cafe, not pressure. An earlier attempt, a one-minute big hourglass (PR #64, ADR `cafe-session-is-a-fixed-time-window`),
was reverted at the owner's request. The reference is Dave the Diver's restaurant shift: a wrong dish cannot be served
and the only way to lose a guest is being slow.

## Decision

- **Trays on a bigger counter.** The display shelf and the pick-a-pastry panel (`CounterTray`) are gone. The counter
  is longer and holds one `PastryTray` per pastry stack in stock (`CounterTrays` lays them out once per stock so
  nothing slides while the witch works): the recipe's own icon piled by how many are left (up to six) and the exact
  count. A jinxed stack has its own tray under rising red smoke. The interact key (or a click on a tray in reach)
  takes one straight from it.
- **Two hands.** `CafeSession` holds `HANDS = 2` items, pastry or drink in any mix; a new item fills the right hand,
  then the left. With both hands full the tray of a pastry she holds puts one back. Drinks are poured away at a new
  sink (or at the espresso machine with both hands full), one per interaction, the last taken first. The espresso
  machine needs a free hand. The two items float at her right and left (two `HeldItemBadge`s).
- **Serving.** At a table one interaction hands the guest everything held that one of its open bubbles asked for,
  right hand first (one `BUBBLE_SERVED` per item). Nothing fits: `DELIVERY_REFUSED`, the guest shakes its head,
  nothing changes. The wrong-item failure is removed: an expired bubble and a hated jinxed pastry (70 / 30 hate /
  love, unchanged) are the only popularity losses.
- **The shift clock.** `BakerySettings.cafe_shift_seconds` (120; 0 = no clock) is run down inside
  `CafeSession.advance`, never by a Timer, so whatever freezes the session freezes the clock: the game menu (tree
  pause) and every onboarding (Obi's tours, the espresso demo). When it reaches zero during an advance the other
  clocks run only up to that moment, then `EndReason.TIME_UP`: held pastries go back, drinks are dropped, every guest
  still in leaves with no penalty. The HUD's small `ShiftClock` (a disc and m:ss, a softer colour in the last 20 s)
  sits under Close shop; the end card says "Time's up!". Guest count, pace and patience are untouched. Unlike PR #64
  this is a small corner clock, twice as long, and the guests already ordered keep their clocks to the end.
- **No happy customers bonus.** The bonus, its settings group, its end-card line and its wake-up summary coin are
  removed. `ShopCustomer.Kind.HAPPY_BONUS` stays only so a save written before can still be read.

## Consequences

- The clock caps what a day can earn: the final economy pass must tune `cafe_shift_seconds`, arrivals and prices
  together with it (no numbers were retuned here).
- Every cafe test that encoded "one item at a time" or "a wrong item fails the bubble" was rewritten; the fuzz now
  covers two hands, jinxed stock and the clock.
- The shop's onboarding (`shop_open_tour`, `shop_serve_tour`) teaches trays, two hands, the one-interaction serve and
  the clock with the same flags, so a save that already saw them does not see them again.
- Clicking a tray is the only mouse action in the room; everything else still works through the interact key and the
  touch interact button. No dragging anywhere in the cafe (the espresso overlay keeps its drags).
