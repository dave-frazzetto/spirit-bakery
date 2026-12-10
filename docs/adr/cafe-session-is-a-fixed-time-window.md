---
type: Architecture Decision Record
title: Cafe session is a fixed time window
description: The cafe session lasts a tunable window (60 s) with an hourglass; guests arrive at the popularity pace inside it, everyone leaves without penalty when it runs out; order spirits collect on entry, apart from the session.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-10T11:50:29Z
status: stable
lifecycle: accepted
deciders: []
---

# Cafe session is a fixed time window

## Status

Accepted

## Context

ADR `live-cafe-session-replaces-the-pre-resolved-shop-opening` made the shop session live, but its length came from
a guest count fixed at the start (`customers_per_session_base` to `_max`, 8 to 16 by popularity): order spirits came
first one by one, then the guests, and the session ended once the last guest left. A session therefore ran from about
1.5 to 3 minutes with no visible end, and the owner wanted a short, readable rush: one minute, a big countdown, guests
coming at a rate.

## Decision

- The cafe session is a time window: `BakerySettings.cafe_session_seconds` (60). `CafeSession` counts its own time
  (`duration`, `time_left`, `time_left_ratio`). Guests arrive one per `Popularity.arrival_interval_for` (retuned to
  10 s at popularity 0 and 4 s at 100), the first at once, only while the window is open. The guest count is no
  longer a setting: `customers_per_session_base` / `_max` and `Popularity.guests_for` are removed.
- When the window runs out the session ends at once (`EndReason.TIME_UP`): the held pastry goes back to the counter,
  a drink is poured away, every queued, seated or eating guest leaves with no penalty, and open bubbles do not count
  as failed. The espresso overlay closes. `CafeSession.run_out()` does the same now (fast forward during the cafe).
- The session may still end earlier: `SOLD_OUT` when nobody is queued or seated and no guest could be served any
  more, and `CLOSED` with Close shop or the kitchen door. The happy customers bonus is paid on `TIME_UP` or
  `SOLD_OUT` with nothing failed and at least one bubble served.
- Order spirits are no longer part of the session. The first time the witch enters the shop front after Pastry Time,
  every order not collected yet comes at once (`OrderPickup.resolve`, through `CafeBridge.order_pickup`); they walk
  in together, collect at the counter in turn and each sale is recorded when its spirit gets there. Opening the cafe,
  leaving or freeing the scene records the sales still pending at once. Go to sleep still fills orders never
  collected.
- The sign only opens the cafe, and only with Open Cafe owned (`CafeBridge.can_start`); without it there is no
  session. An `Hourglass` control on its own canvas layer above the espresso overlay shows the window; it turns red
  and pulses in its last `warning_seconds`.

## Consequences

- A session has a fixed, visible length; popularity now changes how busy the minute is instead of how long it lasts.
- Without Open Cafe the shop front only hosts the order spirits; there is no session and no end card.
- The end card no longer lists orders (they are not part of the session).
- Tests drive the window through settings (`cafe_session_seconds`, arrival intervals) instead of a guest count.
