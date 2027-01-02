---
type: Architecture Decision Record
title: Live cafe session replaces the pre-resolved shop opening
description: A shop session is simulated live by a node-free CafeSession in the shop front; GameState.shop_customers, ShopQueue and walk-ins in ShopOpening are removed; sleep fills uncollected orders.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-09T14:27:36Z
status: stable
lifecycle: accepted
deciders: []
---

# Live cafe session replaces the pre-resolved shop opening

## Status

Accepted. The order parts (order spirits first, uncollected orders filled at sleep) are superseded by `orders-removed-the-cafe-is-open-from-day-one`; the live session stands.
The number of guests is fixed at opening, once the tables have ordered, and never above the pastries on sale (amended 2027-01-02, see
`guests-without-a-chair-buy-at-the-counter-from-the-familiar`).

## Context

ADR `day-cycle-rules-in-core-day` resolves the whole shop opening when Pastry Time ends into a list of
`ShopCustomer` events (`GameState.shop_customers`, `shop_cursor`); the shop front only plays it back and Go to sleep
settles the rest. PRD `cafe-and-popularity` makes serving playable: seated guests with patience clocks, the witch
carrying items, popularity that moves with each delivery, and guest requests rolled from stock and popularity at the
moment they sit. None of that can be decided in advance.

## Decision

- A shop session is live. `features/shop_front/logic/CafeSession` (node-free `RefCounted`, seeded RNG) owns the
  session's rules: order spirits first, guest arrivals, the seat queue, seats, bubbles and patience clocks, pick up /
  put back / deliver, earnings, popularity changes and the happy bonus. It is driven by `advance(delta)` and commands
  and returns events the shop front animates, like the combat engine.
- The espresso mini game's rules are a node-free `EspressoBrew` in `features/shop_front/espresso/logic/`; its scene is
  an overlay inside the shop front feature that reports its drink with a signal (no EventBus hop).
- `core/day/Popularity` holds the shop-wide score rules over `GameState.popularity`.
- `GameState.shop_customers`, `shop_cursor`, `ShopQueue`, the walk-in half of `ShopOpening` and
  `DayCycle.apply_next_customer` are removed. `ShopOpening` keeps the order resolution used at session start and by
  `DayCycle.sleep`, which fills every order not collected. `GameState.shop_session_done_today` limits a day to one
  session; a session is not saved mid-way (leaving the shop front closes it).

## Consequences

- Serving is played and testable headless through `CafeSession`; the scene stays a view.
- Sleeping without opening the shop still sells the orders, so a player who skips the shop is never blocked.
- The rest of ADR `day-cycle-rules-in-core-day` (orders, sleep, rules in `core/day`) still holds.
