---
type: Product Requirements Document
title: Bakery day loop
description: 'A daily bakery loop: spirits'' orders, an optional expedition, preparation, a walkable shop front that opens after Pastry Time, Go to sleep settles sales into permanent Obols; then bakery upgrades bought with Obols.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-08T13:37:06Z
status: stable
lifecycle: approved
resource: https://trello.com/c/0Y7ZPNVW/19-bakery-high-level-loop
owner: []
decisions:
  - day-cycle-rules-in-core-day
  - shared-3d-world-pieces-in-core-world
  - debug-menu-in-the-main-menu
  - bakery-book-overlay-with-sections-and-a-stage
---

# Bakery day loop

## Status

Approved

## Problem

Pastries baked in the night shift have no use: nothing buys them, `gold` is never earned, and the table is locked
until a dungeon run ends, so the bakery has no rhythm of its own. The bakery's challenge should be prioritising known
orders, managing ingredients and allocating the eight preparation slots, with a permanent currency (Obols) to grow the
bakery. Settled in a grilling session on 2026-12-08 (Trello card "Bakery high-level loop").

## Approach

(Orders were removed later, see ADR `orders-removed-the-cafe-is-open-from-day-one`: FR-4 to FR-7 and every mention of orders below are history; the cafe guests of PRD `cafe-and-popularity` are the only demand.) The game runs in days. Each day spirits leave orders on an orders board; the witch may make one optional dungeon
expedition, then prepares at the table (planning + Pastry Time). As soon as Pastry Time ends the shop is open: in the
walkable 2.5D shop front, order spirits collect their orders and walk-ins buy leftovers. A half-moon "Go to sleep"
button ends the day: what has not been watched resolves instantly, leftovers go to compost, and the next morning a
summary of yesterday's sales shows the Obols earned, followed by the new orders. Obols buy bakery upgrades (slice 2).

Delivered in two slices, each its own PR merged before the next: (1) orders, days, Obols, shop front, debug menu;
(2) bakery upgrades.

## Requirements

### Slice 1: day loop, orders, Obols, shop front, debug menu

- FR-1 Day cycle. `GameState.day` counts days from 1. A day: the orders board shows today's orders; the dungeon door
  allows one expedition per day (locked once a run has started, whatever its outcome, until the next day); the table
  allows one preparation per day (planning + Pastry Time); the shop opens when Pastry Time ends. The old rule "the
  table locks after a shift until a dungeon run ends" is removed. The expedition and the preparation are both optional
  and can happen in any order.
- FR-2 Go to sleep (the orders part is removed: sleep only composts the leftovers and advances the day). A half-moon button in a top corner of the kitchen and the shop front (one shared `core/ui` control)
  ends the day at any time: remaining shop customers resolve instantly, pastries left in stock go to the compost bin
  (compost keyed by recipe id, shown by the compost panel), the day advances, the door and table unlock, new orders
  are generated, and the player wakes up in the kitchen.
- FR-3 Wake-up summary (orders and the orders board are removed from it). On waking, a popup in the kitchen summarises yesterday's sales: orders filled and failed (with
  the customer and what was missing), walk-ins served, leftovers sent to compost, Obols earned. It always shows, even
  if the opening was watched. Closing it opens the orders board once that day. If no preparation happened the summary
  says the shop never opened and every order failed. Since PRD `cafe-and-popularity` (FR-4, FR-5) sleep fills orders
  not collected from whatever is in stock even when the shop never opened, every order moves popularity, and the
  summary shows the popularity change.
- FR-4 **Removed (ADR `orders-removed-the-cafe-is-open-from-day-one`; kept as history).** Orders. Each day the game picks orders with a seeded RNG: count in a tunable range (2-4), each with a customer
  (name from a pool, placeholder portrait colour), one recipe, a quantity, and a reward of `RecipeData.order_price` x
  quantity. The quantity is a multiple of or less than the recipe's `base_yield`. Orders are added until the slots
  they need (sum of `ceil(quantity / base_yield) x slot_cost`) fall in a tunable range (6-12 of 8 to start). All
  tunables live in an `OrdersConfig` `.tres`. Day 1's orders exist on the first bakery visit.
- FR-5 **Removed (ADR `orders-removed-the-cafe-is-open-from-day-one`).** Orders board. A kitchen spot opens a panel listing today's orders: customer, recipe x quantity, reward, and an
  ingredient check (for each ingredient the order needs, have vs need, check or cross with the missing count).
- FR-6 **Removed (ADR `orders-removed-the-cafe-is-open-from-day-one`; kept as history).** Planning hints. The planning panel badges recipes that are ordered today ("ordered: N") and shows how many of
  today's orders the current plan would fill.
- FR-7 **Removed (ADR `orders-removed-the-cafe-is-open-from-day-one`; kept as history).** Fulfilment. When the shop opens, orders resolve in board order, all or nothing: an order with enough pastries in
  stock is filled (pastries consumed, full reward), otherwise it fails with no partial pay and no other penalty.
- FR-8 Walk-ins. A tunable number of walk-in customers per day (3 to start, `ShopConfig`) arrive after the order
  customers; each buys one leftover pastry picked at random weighted by `RecipeData.popularity` (0-1), paying
  `RecipeData.walk_in_price` (below the order price); when stock is empty they leave with nothing.
  Superseded by PRD `cafe-and-popularity` (FR-5, FR-9): there are no walk-ins before the Open Cafe upgrade, the
  weight is `RecipeData.demand_weight`, cafe guests follow the shop's popularity, and `ShopConfig` is replaced by
  `BakerySettings`.
- FR-9 Obols. `gold` is renamed `obols` (GameState, EventBus signal, NewGameConfig). They are permanent across days and
  runs; only New Game resets them. An Obols counter with the day label ("Day N") is shown in the kitchen and shop front
  HUD next to the moon button.
- FR-10 Shop front. A new walkable 2.5D room (feature `shop_front`, scene id `shop_front`) with placeholder bakery
  props (counter, display shelf, entrance, kitchen door), the witch and Obi, reached from a kitchen spot. Before
  Pastry Time it is closed and empty. Once open, customers enter as placeholder billboard spirits, queue at the counter,
  show a speech bubble (order taken with thanks, order failed sadly, walk-in purchase, nothing left), coins pop and fly
  to the Obols counter, and they walk out; one customer per `Popularity.arrival_interval()` (PRD
  `cafe-and-popularity`; was about 1.5 s) with a fast-forward button. Each
  customer's sale is counted the moment it plays, so leaving or sleeping only settles the customers not yet seen. The
  kitchen door returns to the kitchen.
- FR-11 Debug menu. A Debug button on the main menu (every build) opens a tabbed debug menu: Bakery (+100 / +1000
  Obols, fill pantry with 5 of every ingredient, add pastries of every recipe, regenerate today's orders, sleep now,
  clear compost), Dungeon (set the witch's max HP, unlock the door today), Cards (add any card to the deck, remove one,
  reset to the starting deck), Combat (opens the Combat Test scene; its main-menu button moves here). A bottom bar
  offers "Start fresh game at bakery" (resets GameState, skips prologue and intro, lands in the kitchen on day 1),
  "Go to bakery" and "Back".

### Slice 2: bakery upgrades

- FR-12 Upgrades are `BakeryUpgrade` `.tres` resources (id, name, description, cost, `requires`, numeric effect fields),
  each bought once, owned ids in `GameState.bakery_upgrades`. An upgrade whose requirements are not all owned is hidden.
- FR-13 Upgrades are bought in the spell book's Upgrades section (opened from the cauldron; PRD
  `spell-book-planning` FR-10; it replaced the renovation ledger spot and its Upgrades panel on 2026-12-09): the page
  lists what can still be bought (placeholder icon, name, description, cost, Buy disabled with the reason when
  unaffordable or a requirement is missing), the stage lists what is owned with its effect. The same book has a
  Familiars section (Obi and unknown familiars, display only).
- FR-14 A node-free `BakeryModifiers` sums owned upgrade effects; the shop opening, yield, spoilage and garden rules
  read it.
- FR-15 First catalogue (costs are placeholders): Open Cafe (60, +3 walk-ins, tables and chairs appear in the shop
  front); Fridge (300, ingredients no longer spoil); Stand Mixer (120, +1 pastry per batch); Second Oven (250, requires
  Stand Mixer, +1 more per batch); Coffee Machine (80, requires Open Cafe, each walk-in also buys a drink for +2
  Obols); Barista (150, requires Coffee Machine, +2 walk-ins); Fancy Drinks (120, requires Coffee Machine, drinks +3
  Obols); Waiter (150, requires Open Cafe, +2 walk-ins); Open Garden (200, a garden spot appears in the kitchen; each
  morning it turns every 3 compost items into 1 random common ingredient, up to a daily cap, removing the compost used).
  Superseded by PRD `cafe-and-popularity` FR-10: Waiter and Barista are removed, Open Cafe only adds the tables (cafe
  guests come with it), Coffee Machine is the Espresso Machine and Fancy Drinks the Milk Steamer, with no flat drink
  income.
- FR-16 The debug menu's Bakery tab can buy or remove each upgrade.

## Non-Goals

- Grandma's bedroom. (Obi's constellation skill tree, once a non-goal here, is now PRD `familiar-constellations`.)
- Saving to disk.
- Onboarding, Obi lines or story beats for the new loop.
- Customer trust, reputation or individual customer behaviour; penalties for failed orders.
- A walkable garden, planting or seeds; any other use of compost.
- Final art, audio and balance: every price, count and cost is a placeholder.

## Success Metrics

- A player can play several days by hand: orders, optional expedition, preparation, watching or skipping the opening,
  sleep, summary, Obols growing, upgrades bought (slice 2), with no soft-lock.
- Unit tests cover order generation, the opening (fulfilment, walk-ins, settlement), sleep / day advance and (slice 2)
  `BakeryModifiers` and the garden, without pinning designer numbers.
- Existing playthrough and no-soft-lock tests still reach the bakery.

## Open Questions

- What failed orders should cost later (trust, reputation)?
- When the bedroom arrives, does the moon button also appear there and does waking happen there?
