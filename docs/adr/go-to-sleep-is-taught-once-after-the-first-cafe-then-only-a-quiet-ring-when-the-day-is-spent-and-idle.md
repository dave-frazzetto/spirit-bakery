---
type: Architecture Decision Record
title: Go to sleep is taught once after the first cafe, then only a quiet ring when the day is spent and idle
description: Obi's Go to sleep line plays once, right after the first cafe session's end card; afterwards no line, only the moon's ring lights when the day is spent (expedition used, cauldron cold, shop held or nothing to sell) and nothing was pressed for BakerySettings.sleep_hint_idle_seconds (20 s); the idle time is transient
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T22:39:36Z
status: stable
lifecycle: accepted
deciders: []
---

# Go to sleep is taught once after the first cafe, then only a quiet ring when the day is spent and idle

## Status

Accepted

## Context

Player feedback (Trello "Going to sleep after the cafe shift is not onboarded"): at the end of the shift players do not
know how to go to sleep and start the next day. Obi's one-step sleep tour (`data/bakery/sleep_tour.tres`) already
played after the first session's end card, but its line was long, it appeared once, and after that nothing ever pointed
at the small Go to sleep moon in the `DayHud` again. The owner wants the hint the first time, right after the end of
the first cafe session, and afterwards only when the player seems stuck, without repeated Obi lines.

## Decision

- First time: unchanged trigger. `ShopOnboarding.sleep_tour_due()` (today's session held, flag `sleep_tour_seen`
  unset) plays Obi's line right after the first session's end card is closed (in the bakery when she left through the
  kitchen door). The line is shorter and now also says the moon will glow whenever the day is done.
- Afterwards: no line. The moon's breathing ring (`SleepButton.set_hint`) lights when the player seems stuck:
  `SleepHint.day_is_spent()` (today's expedition used, the cauldron done: cold after Pastry Time, or nothing it could bake tonight, no known
  recipe the pantry covers (`DayCycle.can_bake_tonight()`); and the shop cannot hold a session: held,
  never opened, or nothing to sell, `DayCycle.has_something_to_sell()`) and nothing pressed for
  `BakerySettings.sleep_hint_idle_seconds` (20 s, placeholder). Node-free rules in `core/day/sleep_hint.gd`.
- The idle count is a `SleepIdleRing` node inside `DayHud`, so the bakery and the shop front share one implementation.
  Any key, mouse button, touch or joypad press, or anything held (walking), restarts it; it does not count while the
  moon is disabled (a running session), the tree is paused (game menu) or the host blocks it (a panel, tour or
  dialogue: `DayHud.set_sleep_hint_blocked`). Once lit the ring stays until the scene changes.
- The idle time is transient: never saved, every scene starts it again. No save change.

## Consequences

- A player who does nothing on a spent day sees the moon glow after 20 s; one who is busy (the shop still open with
  stock, the door or the cauldron still available) is never nagged.
- A day where she skips the dungeon is never "spent", so the ring never shows there; the first-time line still covers
  the first session.
- Mouse motion alone does not count as activity: a player waving the pointer around without clicking is treated as
  stuck.
- A day with nothing to bake (an empty pantry, or an empty book after the first defeat at the abyss edge) counts as a
  cold cauldron, so the player most likely to be stuck still gets the ring, even though no cafe session ever played
  Obi's first-time line.
- The ring is a code onboarding in `data/onboarding/catalogue.tres` (`sleep_moon_ring`, marker in
  `core/ui/sleep_idle_ring.gd`), tagged `going_to_sleep` and `day_cycle`.
- The threshold is a placeholder for the final balancing pass.
