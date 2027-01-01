---
type: Product Requirements Document
title: Cafe and popularity
description: A shop-wide popularity score, live cafe sessions with seated guests served by the witch, and an espresso mini game with drink orders, built in five stages.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-09T14:27:36Z
status: stable
lifecycle: shipped
resource: https://trello.com/c/bPsCtklk/41-cafe-espresso-machine-and-popularity-sdd
owner: []
decisions:
  - live-cafe-session-replaces-the-pre-resolved-shop-opening
  - bakerysettings-replaces-shopconfig
  - recipe-cost-tier-derived-from-walk-in-price
  - popularity-only-scales-cafe-guests-it-never-gates-what-they-order
  - guests-without-a-chair-buy-at-the-counter-from-the-familiar
  - day-cycle-rules-in-core-day
  - the-cafe-shift-is-two-hands-trays-and-a-two-minute-clock
---

# Cafe and popularity

## Status

Shipped (all five stages merged; stage 5, drinks in guest orders, completes FR-14..FR-30)

Amended 2026-12-19 (ADR `popularity-only-scales-cafe-guests-it-never-gates-what-they-order`): popularity tiers and
recipe cost tiers are removed. FR-2, FR-7, FR-8 and the tier parts of FR-6 and FR-16 no longer apply: guests order
any pastry in stock and any unlocked drink; popularity only scales guest count and pace.

Amended 2027-01-02: never more guests come than there are pastries on sale (FR-12, FR-14, FR-16).

## Problem

The shop front is a spectacle: every customer is resolved the moment Pastry Time ends and Go to sleep settles whoever
was not watched, so serving needs no play and good or bad service changes nothing. The cafe upgrades only add flat
walk-ins and drink income. The design (SDD "Spirit Bakery - Cafe, Espresso and Popularity Spec", Trello card 41) wants
a cozy service layer: a popularity score that rewards good service and decides how busy the shop gets and which
pastries guests buy, a cafe where the witch carries pastries to seated guests, and an espresso mini game for drink
orders. Decisions settled in a grilling session on 2026-12-09.


Update (ADR `orders-removed-the-cafe-is-open-from-day-one`): orders are removed and the cafe is open from day one. Every mention below of orders, order spirits, the Open Cafe upgrade and "without the cafe" is superseded: FR-5 and FR-13 are removed, guests are the only visitors from day one, the popularity tunables are `serve_win_popularity` / `serve_fail_factor`, and there is no fast forward in the shop.

## Approach

Popularity is one shop-wide score in `GameState`. The shop is no longer pre-resolved: once a day, after Pastry Time,
the witch opens the shop at its sign and a live session runs in the shop front (node-free `CafeSession`). Order spirits
come first and collect automatically; with the cafe owned, guests then sit at chairs, show order bubbles with patience
clocks, and the witch walks pastries (and, later, drinks made in the espresso mini game) to them. Going to sleep fills
any orders not collected. Built in five stages, one PR each, merged in order: (1) settings and popularity, (2) shop
session and cafe pastries, (3) espresso mini game, espresso only, (4) milk drinks, (5) drinks in guest orders.

## Requirements

### Popularity and settings (stage 1)

- FR-1 `GameState.popularity` is an int from `popularity_min` to `popularity_max` (0 to 100), starting at
  `popularity_start` (10) on a new game, saved with the game. Every change goes through `core/day/Popularity`, clamps,
  and emits `EventBus.popularity_changed`.
- FR-2 Popularity has three tiers, low / mid / high, split by two `BakerySettings` thresholds (placeholder: mid from
  33, high from 66).
- FR-3 Every tunable of this PRD lives in `BakerySettings` (`data/bakery/bakery_settings.tres`), which replaces
  `ShopConfig` (ADR `bakerysettings-replaces-shopconfig`): the SDD section 4 values plus tier thresholds, guest mix
  weights and espresso targets.
- FR-4 Popularity changes: a filled order or a correct delivery gives `+serve_win_popularity` (4); a failed order,
  an expired bubble or a wrong delivery gives `-serve_win_popularity * serve_fail_factor` (-2).
- FR-5 **Removed.** Go to sleep fills every order not yet collected from stock (board order, all or nothing): filled orders pay
  their reward and raise popularity, unfilled ones lower it. Before the Open Cafe upgrade there are no walk-ins at all:
  only orders sell, the rest goes to the compost at sleep.
- FR-6 The `DayHud` shows popularity everywhere it appears: the number, the tier word and a +N / -N float on change.
- FR-7 A recipe's cost tier comes from its `walk_in_price`: below `cost_tier_mid_from` (5) low, below
  `cost_tier_high_from` (10) mid, else high (ADR `recipe-cost-tier-derived-from-walk-in-price`). Prices are spread:
  Plain Bun 2 / 4 (walk-in / order), Bat-wing Biscuits 3 / 5, Toad-eye Tart (was Frog-eye Tart) 6 / 9, Substance Souffle 7 / 10, Dream
  Cake 12 / 16. The order price stays above the walk-in price.
- FR-8 The spell book's recipe page shows each recipe's cost tier as 1 to 3 coin pips and, when it is above the
  current popularity tier, "Cafe guests won't order this until popularity is <tier>".
- FR-9 `RecipeData.popularity` is renamed `demand_weight` (a hidden designer weight for which pastry a guest picks).
- FR-10 (Open Cafe is deleted; the cafe is open from day one) Upgrades: Waiter, Barista and `BakeryUpgrade.extra_walk_ins` are removed; Open Cafe only adds the tables;
  `drink_income` and `ShopCustomer.drink_obols` are removed. The coffee machine becomes the Espresso Machine (espresso
  drinks, id `espresso_machine`) and the fancy drinks the Milk Steamer (milk drinks, id `milk_steamer`).
- FR-11 Debug menu, Bakery tab: popularity slider 0-100 and -10 / +10 buttons, "Reopen the shop today", popularity
  and its tier on the status line.

### Shop session and cafe pastries (stage 2)

- FR-12 One session a day, available once today's Pastry Time is done (`GameState.shop_session_done_today`). The
  witch opens it at the shop sign (interact; `TouchActionButton` in touch mode). It ends when every visitor is handled
  or no guest could be served, with the Close shop button in the shop HUD, or when the witch leaves through the
  kitchen door (with a confirm). Closing early has no penalty.
- FR-13 **Removed.** Order spirits come first, at the counter, automatically (today's sale, bubble and coin shower), at the
  arrival pace. Their pastries are reserved at session start. Without the cafe a session is only the order spirits.
- FR-14 From day one guests come (no upgrade): `round(lerp(customers_per_session_base, customers_per_session_max,
  popularity / 100))` of them, but never more than the pastries on sale: drink-only guests count too, and of the
  jinxed pastries at most one per chair; the counter never gets more guests than the plain ones the tables
  left over. Without a pastry the shop does not open. The chairs fill first. Those with a chair all come at opening; those at the counter one every
  `lerp(arrival_interval_seconds_low, _high, popularity / 100)` seconds. The linear scaling may later become a curve without gameplay code changes.
- FR-15 One guest per chair of every placed `CafeTable` (seat markers in the table scene; 6 seats today). A chair
  that becomes free is not taken again. All other guests buy at the counter, where the witch's familiar stands during
  the shift and sells by himself: one plain pastry each at `walk_in_price`, never one a seated guest asked for, the kind
  with the most left first; no drinks, no popularity. With nothing left the guest leaves without buying, no penalty. Once
  the last seated guest has left the line is served quickly (`counter_quick_seconds`) and the shift ends (ADR
  `guests-without-a-chair-buy-at-the-counter-from-the-familiar`).
- FR-16 A guest's bubbles are rolled when they sit: pastry candidates are recipes in stock, not promised to a seated
  guest, with a cost tier at or below the popularity tier, picked by `demand_weight`; drink candidates (stage 5) are
  drinks whose `requires_upgrade` is owned, with the same tier rule. The mix is weighted pastry only / drink only /
  both (placeholder 45 / 25 / 30) among the possible options. There is a pastry for every guest who sits (FR-14), and the
  session ends once no further guest could be served, without penalty.
- FR-17 Each bubble shows the item's icon (the same icon as its counter tray) and its own patience clock
  (`pastry_patience_seconds` 60, `drink_patience_seconds` 75). The bubble pops up and its clock starts when the guest
  sits down at its chair (at the latest `guest_walk_max_seconds` after getting it); a guest still walking there cannot
  be served. An expired bubble fails.
- FR-18 Serving (ADR `the-cafe-shift-is-two-hands-trays-and-a-two-minute-clock`): the big counter holds one tray per
  pastry stack in stock (the recipe icon piled by how many are left, the exact count as a number; a jinxed stack is its
  own tray under red smoke). At a tray, interact (or a click on it) puts one pastry in a free hand: the witch has
  two hands, filled right then left, pastry or drink in any mix, shown floating at her right and left. With both hands
  full, the tray of a pastry she holds takes one back. A drink is poured away at the sink (or the machine with both
  hands full), one per interaction, the last taken first. At a table, interact goes to the nearer chair whose open
  bubble a held item matches, else to the nearer seated guest.
- FR-19 At a table one interaction hands over everything held that the guest asked for, right hand first. A correct
  pastry pays `walk_in_price * (1 + table_service_money_bonus)` (+50%, rounded down) and raises popularity; a drink
  pays its price. If nothing held fits, the guest shakes its head: nothing changes, no penalty, the items stay held. A
  wrong item can never be served; an expired bubble (and a hated jinxed pastry) is the only popularity loss.
- FR-20 A guest leaves once every bubble is resolved, after eating for `eating_seconds` when at least one bubble was
  served; the chair stays free.
- FR-21 The shift clock: opening the shop starts `cafe_shift_seconds` (120) on a small clock in a corner of the HUD.
  It runs only while the session runs (the game menu and onboarding freeze it). At zero the shop closes: guests not
  served yet leave with no penalty and held items go back. The shop can still end earlier on its own or with Close
  shop. There is no happy-customers bonus (removed with the clock).
- FR-22 Every session ends with a card: why it ended (closed, closed early, time's up), orders served and failed and
  Obols at the tables, pastries sold and Obols at the counter, the total, popularity change.

### Espresso mini game (stages 3 and 4)

- FR-23 With the Espresso Machine owned, the machine stands behind the counter. Interacting with empty hands opens the
  mini game, a full-screen 2D overlay of the shop front; the shop keeps running underneath and every clock keeps
  ticking (except during the onboarding demo, FR-31). When several drink bubbles are open a ticket rail asks which to make (oldest first); with one it opens
  straight away; with none open it opens with no ticket.
- FR-24 Screen and steps as in SDD section 8: order ticket (tap to zoom and read the name), the ticket guest's
  patience clock, trash bin (drag a cup or the jug to start over), Done button (the screen never closes by itself).
  Grind: one click single, two clicks double; brew: drag the cup into the machine, put the cup under the portafilter,
  press brew, the pour ends by itself.
- FR-25 Stage 4, Milk Steamer owned: fill the jug from the oat milk carton into a target zone; steam with a rising
  thermometer, stop inside the target range, overshoot means redo; pour onto the cup and draw latte art (unscored),
  confirmed with a button.
- FR-26 Done with a drink puts it in the witch's hands; Done with nothing (or closing) hands over nothing. The drink
  is not bound to the ticket's guest.
- FR-27 Mouse drag and drop and touch drag both work.

### Espresso onboarding (wordless)

- FR-31 No text on the bench explains the steps (no step hint line; station tooltips only name the station). The first
  time the machine is opened, a wordless onboarding demo plays: a ghost hand acts out the routine on the real bench
  (espresso part: grind twice, into the machine, under the portafilter, Brew, the pour; milk part: fill the jug into
  the target zone, steam and stop inside the band, jug onto the cup, a latte-art heart, Confirm; then a tap on Done).
  The espresso part plays on the first use, the milk part on the first use with the Milk Steamer owned (back to back
  when both are new); each part once per game (story flags `espresso_tour_seen`, `milk_tour_seen`, set as it starts,
  reset by New Game, set by the debug end game). A Skip button (or Esc) ends it and counts as seen; there is no
  replay. While it plays the bench ignores input and the whole cafe is frozen (patience clocks, arrivals, walkers);
  it ends on a clean bench. Failures speak without text: an overfilled jug shows milk over the rim, a scalded jug
  turns brown and smokes, a drink nobody orders gets a red cross, and the trash bin pulses until the ruined item goes
  in. Pacing is tunable on `EspressoTour`; which parts play is the node-free `EspressoTourPlan`.

### Shop onboarding

- FR-32 Serving is taught once per save by Obi, in the same spotlight tour as the spell book's recipes (`GuidedTour` in
  `core/ui/guided_tour/`, lines in `data/bakery/*_tour.tres`). After the first bake the bakery's shop door glows until
  the serving part was seen. In the shop: on arrival he shows the pastries and the sign; at the first seated guest who
  wants a pastry he shows the bubble, the counter and the table, with the cafe frozen; at the first guest
  at the counter he says that he sells there; once the session has ended and
  its card is closed (or back in the bakery, when she left) he points at the Go to sleep moon: she wakes up in the real
  world and will be back next night, and the moon glows whenever the day is done. Clicking the moon there sleeps at once,
  otherwise it keeps a breathing ring. Later days get no line: the moon's ring alone lights once the day is spent
  (expedition used, cauldron cold or nothing to bake, shop held or nothing to sell) and nothing was pressed for
  `BakerySettings.sleep_hint_idle_seconds` (`SleepHint`, ADR
  `go-to-sleep-is-taught-once-after-the-first-cafe-then-only-a-quiet-ring-when-the-day-is-spent-and-idle`). Each
  part has its own story flag, set when it ends or is skipped (`ShopOnboarding` in `core/day/`); the debug end game and
  Jump to day set them. It does not count as the day's spell book onboarding.

### Drinks in guest orders (stage 5)

- FR-28 `DrinkData` (`core/data_types/drink_data.gd`): id, display name, icon or placeholder colour, shots, needs
  milk, price (Obols), `requires_upgrade`. One `.tres` per drink in `data/drinks/`, listed in
  `data/drinks/drink_menu.tres`. Starting menu: espresso single and double (Espresso Machine), cappuccino single and
  double (Milk Steamer).
- FR-29 A correct drink pays its price (no table bonus) and raises popularity. A drink that differs from the bubble's
  (shot count, or milk) is wrong and fails the drink bubble (FR-19).

### Tests

- FR-30 Unit tests on in-memory fixtures for `Popularity`, the tiers, `CafeSession` and `EspressoBrew`: clamping, win
  and half-win deltas, guest count and arrival scaling, table bonus, who sits and who buys at the counter, guest rolls, wrong-item rules,
  drink correctness, two hands, serving everything that fits, the shift clock. Existing playthroughs follow the new flow; new session playthroughs at
  stage 2 (cafe pastries) and stage 5 (cafe plus espresso). The mini game stages are checked by screenshots.

## Non-Goals

- Scoring latte art, tips.
- Popularity decay over time.
- Tier-gating the daily orders: only cafe guests follow the popularity tier.
- Real art, audio and animation polish: placeholders through the shared billboard and ArtView pieces.
- Balance: prices, upgrade costs and session numbers are placeholders tuned later.

## Success Metrics

- A full day with the cafe owned is played from opening the shop to its end card with no soft lock (playthroughs and
  `test_no_soft_lock`).
- Serving well raises popularity, which visibly brings more guests and unlocks mid and high tier recipes in guest
  orders.
- Every tunable is edited in `bakery_settings.tres`; a drink is added by adding a `.tres`.

## Open Questions

- Final values for the shift clock, drink prices, patience clocks and tier thresholds (playtests).
- Whether customer count and arrival pace should follow a curve instead of a line.
