---
type: Architecture Decision Record
title: Orders removed; the cafe is open from day one
description: Spirits' daily orders, the orders board, OrderGenerator, ShopOpening and the Open Cafe upgrade are removed; guests and drinks are the only demand from day one, popularity tunables are serve_*, fast forward is gone, save version 4.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-16T10:42:52Z
status: stable
lifecycle: accepted
deciders: []
---

# Orders removed; the cafe is open from day one

## Status

Accepted. Supersedes the order parts of `day-cycle-rules-in-core-day` (daily orders, `OrderGenerator`, `ShopOpening`,
orders filled at sleep; its sleep, shop session and shop log rules stand) and of
`live-cafe-session-replaces-the-pre-resolved-shop-opening` (order spirits first, uncollected orders filled at sleep;
the live `CafeSession` stands).

## Context

Each day 2-4 spirits left orders on a kitchen board, collected first in the shop, and sleep filled the rest from stock.
Once the live cafe exists, guests with bubbles and patience clocks are the real service loop; orders were a second,
parallel demand path gated the other way round (the cafe was behind the Open Cafe upgrade). Playtests showed the
board adding bookkeeping without play. The owner decided to remove orders and open the cafe from the first day.

## Decision

- Orders are removed: `CustomerOrder`, `OrdersConfig`, `OrderGenerator`, `ShopOpening`, the orders board (spot and
  panel), "ordered: N" planning badges, `GameState.current_orders` and the order shop log kind.
- The cafe is open from day one. The Open Cafe upgrade and its catalog entry are deleted; the Espresso Machine
  (`coffee_machine`) no longer requires it.
- Popularity tunables are renamed `serve_win_popularity` and `serve_fail_factor` (was `order_win_popularity`,
  `order_fail_factor`), values unchanged: a correct serve gives +win, a failed bubble loses win x fail factor.
- Go to sleep only composts unsold pastries and advances the day; the wake-up summary no longer lists orders.
- Fast forward (F, `ShopHud` button, touch button, `fast_forward_speed`) is removed from the shop. `world/Shopper`
  stays (guests use it).
- `SaveFile.SAVE_VERSION` goes 3 -> 4 (the saved shape lost orders); older saves are discarded by the strict
  versioning rule. No balance numbers change.

> Amended 2026-12-30 by ADR `internal-names-match-player-facing-names-and-renamed-saved-ids-are-mapped-on-load`: `coffee_machine` is
> `espresso_machine` now.

## Consequences

- One demand path: guests, by popularity and stock. Simpler day loop, summary, debug menu (no regenerate-orders) and
  save.
- Day 1 already has tables, guests and the popularity gate on recipes; recipe `order_price` is no longer used.
- Existing saves are lost on the next launch (the discard notice shows).
- The earlier ADRs stay as history for their non-order rules.
