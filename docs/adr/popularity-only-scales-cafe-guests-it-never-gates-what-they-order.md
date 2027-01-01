---
type: Architecture Decision Record
title: Popularity only scales cafe guests, it never gates what they order
description: Cafe guests order any pastry in stock and any unlocked drink whatever the popularity; popularity only scales guest count and arrival pace. Recipe cost tiers and popularity tiers are removed.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T15:43:36Z
status: stable
lifecycle: accepted
deciders: []
---

# Popularity only scales cafe guests, it never gates what they order

## Status

Accepted. Supersedes [recipe-cost-tier-derived-from-walk-in-price](recipe-cost-tier-derived-from-walk-in-price.md).

Amended 2027-01-02 (Trello #184): the guests popularity brings are capped at the pastries on sale
(`Popularity.guests_with_stock`, details in `guests-without-a-chair-buy-at-the-counter-from-the-familiar`). What they order is
still never gated. The sign now refuses to open without a pastry, also when drinks are unlocked.

## Context

Playtest feedback: a new game starts at popularity 10 (low tier), while Frog Eye Tart (6 Obols) and Substance Souffle
(7) were mid cost tier and Dream Cake (12) high. A player who baked one of them on day one opened the shop, nobody could
order anything, and the session ended in the same frame: the shop looked impossible to open, and its one session of
the day was spent. The planning book's coin pips and "won't order this until popularity is Mid" note did not make the
rule understandable. The player asked to either make the rule clearer or drop it.

## Decision

Drop the gate. A cafe guest may order any pastry left on the counter (demand weight above 0) and any unlocked drink,
whatever the popularity. Popularity stays as one visible score that only scales how many guests a session brings and
how fast they arrive (`Popularity.guests_for`, `Popularity.arrival_interval_for`); served guests raise it and failures
lower it as before. Removed: `Popularity.Tier`, `tier_for`, `tier_name`, `cost_tier`, `recipe_tier`,
`guests_may_order`; `BakerySettings` popularity tier thresholds, tier names and cost tier thresholds; the recipe row's
cost pips and tier note; the tier word in the day HUD, the wake-up summary and the debug menu. The shop sign also
refuses to open a session with no pastry and no drink to sell (it would end at once), saying why.

## Consequences

- What sells is now only a question of stock and demand weight; pricier recipes simply earn more.
- Progression through popularity is softer: it brings more and faster guests, not new menu items. If a gate comes back
  later it must be visible at the moment of baking, not only in a tooltip.
- Saves are unchanged (`GameState.popularity` stays).
