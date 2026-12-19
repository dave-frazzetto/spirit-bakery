---
type: Architecture Decision Record
title: Bakery upgrades have an active switch
description: 'BakeryUpgrade.active (default on): an inactive upgrade is out of the spell book shop and the debug end game and dropped from a save on load; the debug menu still grants it; only the Espresso Machine and the Fridge stay on sale'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T11:16:11Z
status: stable
lifecycle: accepted
deciders: []
---

# Bakery upgrades have an active switch

## Status

Accepted

## Context

The prototype sells six bakery upgrades. Four of them (Milk Steamer, Stand Mixer, Second Oven, Open Garden) widen the day loop more than this prototype needs, and the cappuccinos and the garden lean on them. Deleting them would break the drinks that require the Milk Steamer and lose working content; ADR `cards-have-an-active-switch` already solved the same problem for cards.

## Decision

`BakeryUpgrade.active` (default on, `is_active()`), as for cards:

- `UpgradeShop.visible_upgrades` and `can_buy` skip an inactive upgrade, so the spell book's Upgrades pages never offer it.
- `SaveReader.upgrades` drops an owned inactive upgrade on load (an unknown id still refuses the save).
- The debug menu lists it as "(inactive)" and can grant it; while owned its effects apply (`BakeryModifiers` sums every owned upgrade). The debug end game grants only active upgrades.
- The catalog keeps every upgrade; a designer turns one back on in the Inspector.

Only the Espresso Machine and the Fridge are active. The cappuccinos stay on the drink menu, locked behind the inactive Milk Steamer.

## Consequences

- A save that owns a hidden upgrade loses it on load, without a refund.
- Turning an upgrade back on is a one-field data change.
- The same release trims Obi's star chart to the Heart plus three defense and three attack stars; a saved star that is no longer on the chart is dropped and its ranks return to the unspent pool (the stars bought are kept), so old saves still load.
