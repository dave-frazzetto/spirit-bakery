---
type: Architecture Decision Record
title: Guests without a chair buy at the counter from the familiar
description: Never more guests come than there are pastries on sale; one guest per chair sits at opening and a freed chair stays free; every other guest buys one plain pastry at the counter at the normal price from the witch's familiar, who sells by himself; pastries a table asked for are reserved, the counter gives no popularity and no drinks, and it hurries once the tables are empty.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-30T19:51:00Z
status: stable
lifecycle: accepted
deciders: []
---

# Guests without a chair buy at the counter from the familiar

## Status

Accepted. Refines [the-cafe-shift-is-two-hands-trays-and-a-two-minute-clock](the-cafe-shift-is-two-hands-trays-and-a-two-minute-clock.md)
(the tables, the hands and the clock stay; the standing queue for a chair is gone).

Amended 2027-01-02 (Trello #184): never more guests come than there are pastries on sale ("How many come").

## Context

A shift brings 5 to 18 guests by popularity, for 6 chairs. Whoever found no chair waited in a line inside the entrance and
took the next free one, so a popular shop meant one long run of tables and, with drinks, the clock ran out on most of
them. The owner wants the familiar to have a part in the shop, and the guests at the tables to be the ones who matter.
A timed one-minute cafe (PR #64) was rejected before: no new countdown.

## Decision

- **How many come** (amended 2027-01-02). The smaller of what popularity brings and the pastries on sale at opening, so nobody
  comes to an empty counter. A guest who only wants a drink counts like the others. A jinxed pastry is never sold at the
  counter, so at most one per chair counts. Once the tables have ordered, the counter gets no more guests than the plain
  pastries they left over; the guest count shown is this final number. Without any pastry the shop does not open, even with drinks unlocked.
- **Who sits.** The chairs fill before anyone is sent to the counter. As many as there are chairs (counted in the room)
  sit, all when the shop opens. A chair that becomes free is not taken again. All others go to the counter.
- **Who sells.** The witch's familiar sits on the counter's left end for the whole shift instead of following her, and
  sells by himself. The game always gives her a familiar with her in the bakery (Obi), so there is no case without one.
- **What a counter guest buys.** One pastry at its walk-in price: no table bonus, no drinks, no popularity. Never a jinxed
  one, and never one a seated guest has asked for: it is reserved from the order on (a plain one in the witch's hands
  covers an order too).
- **What he sells next.** The kind with the most left to sell, so the rare ones stay for the tables; between equals the
  cheaper one, then the order of the book.
- **Nothing left.** Only when the witch carries the last plain ones at that moment. The guest leaves without buying, with a greyed pastry "x0" and a cross. No penalty.
- **Pace.** Counter guests come `arrival_interval_seconds_low` / `_high` apart (the numbers were there, unused since the
  chairs fill at once), the first at opening; each takes `counter_serving_seconds` (6). With 12 at the counter that is
  72 s, inside the 120 s shift.
- **The end.** Once the last seated guest has left, what the witch holds goes back on the trays, she can take nothing
  more, and the guests still to come are served `counter_quick_seconds` (1) apart. Then the shift ends. Nothing sellable
  left ends it at once.
- **The log.** A counter sale is a `ShopCustomer` of the new kind `COUNTER`, paid and taken from stock at once like
  every other sale, so leaving early or loading a save keeps the books right. The keys of the save are the same, so
  `SAVE_VERSION` stays. The end card and the morning summary show tables and counter apart.

Rejected: filling freed chairs again (owner), a familiar who only sells when told to (one more job for the player), and
random counter orders (they would buy the pastries the tables may still want).

## Consequences

- (2027-01-02) A small bake brings a small shift, whatever the popularity. A drink-only guest may leave a pastry unsold,
  and so may a table that gets a jinxed pastry instead of the plain one reserved for it.
- At most as many guests as chairs give popularity and table money in a shift, so popularity grows more slowly in a full
  shop and each guest at the counter pays a third less than at a table. No price or number was retuned here.
- With drinks and many guests a shift earns more than before, because the counter sells while the witch brews.
- `CafeSession` runs the counter inside `advance`, so whatever freezes the session freezes the counter too, and the
  economy sim plays it without a bot of its own.
- `counter_serving_seconds` times the most counter guests must stay under `cafe_shift_seconds`; `test_cafe_counter`
  checks it on the real settings.
