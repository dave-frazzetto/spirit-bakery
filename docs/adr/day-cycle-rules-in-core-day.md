---
type: Architecture Decision Record
title: Day cycle rules in core day
description: Orders, the shop opening and sleep are node-free rules in core/day shared by bakery, shop front and debug menu; the opening is computed once when Pastry Time ends as a customer event list applied one by one, and sleep settles the rest.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-08T13:37:06Z
status: stable
lifecycle: accepted
deciders: []
---

# Day cycle rules in core day

## Status

Accepted. The order parts (daily orders, `OrderGenerator`, `ShopOpening`, orders filled at sleep) are superseded by `orders-removed-the-cafe-is-open-from-day-one`; the rest stands.

## Context

The bakery day loop (PRD `bakery-day-loop`) needs rules used by three features: the bakery (orders board, planning
hints, wake-up summary), the new shop front (plays the opening) and the debug menu (regenerate orders, sleep now). A
feature may only use `core/` and `data/`, so these rules cannot live in any one feature. The opening can be watched
partly in the shop front and finished instantly by Go to sleep, and both must give the same result.

## Decision

- Node-free `RefCounted` rules live in `core/day/`: `OrderGenerator` (seeded orders from `OrdersConfig` and the recipe
  book), `ShopOpening` (resolves orders in board order, all or nothing, then walk-ins weighted by popularity, against a
  stock snapshot) and `DayCycle` (open the shop, apply one customer, sleep: settle the rest, leftovers to compost,
  summary, next day, new orders).
- The opening is computed once, when Pastry Time's result is applied, into an ordered list of customer events stored in
  `GameState` with a cursor. The shop front applies events one at a time as they play (pastries out, Obols in);
  sleeping applies the remaining ones. Watching and skipping are the same code path, so they always agree.
- The day's orders, the opening, the door and table locks for the day and yesterday's summary are plain fields in
  `GameState`. The old "shift locked until a run ends" rule is replaced: the table locks after the day's preparation
  and the door after the day's run starts; both unlock on sleep.
- Runtime order and opening objects are built fresh each day; shared `.tres` resources are never mutated.

## Consequences

- One unit-testable place for the bakery economy; slice 2's `BakeryModifiers` plugs into `ShopOpening` and the yield
  and spoilage rules.
- Debug pastries added after the shop opened are not sold that day (the opening is a snapshot); they go to compost on
  sleep.
- Refines ADR `night-shift-planning-slots-reservation-and-spoilage`: its "locked until a run ends" part is replaced by
  the daily lock.
