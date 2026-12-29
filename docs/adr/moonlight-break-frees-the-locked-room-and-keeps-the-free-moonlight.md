---
type: Architecture Decision Record
title: Moonlight break frees the locked room and keeps the free moonlight
description: A sequence break frees the locked (silver) room and keeps the free (yellow) Moonlight; the breaking card starts the new sequence, adds its +1 and a breaking spender pays from the kept free Moonlight; only the end of the turn empties the meter; supersedes the reset-on-break rule of the reserve-meter ADR
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T21:05:30Z
status: stable
lifecycle: accepted
deciders: []
---

# Moonlight break frees the locked room and keeps the free moonlight

## Status

Accepted. Supersedes ONE rule of `moonlight-is-a-reserve-meter-with-locked-room-reset-on-every-break` (PR #198): "every
sequence break restarts the meter at zero". Everything else of that ADR stays (cap 10, free plus locked never above it,
a payment locks its cost while its card is in the sequence, Moon-phase link payments lock on the Moon-phase entry, a card
leaving the sequence frees its room, only free Moonlight pays). PRD `new-moonlight-meter`.

## Context

The owner's correction (2026-12-24): the Moonlight not yet spent should not vanish when the sequence restarts. Only the
end of the turn empties the meter. The reset on every break made a break cost the replays AND every unit of Moonlight,
which felt like the meter "going weird" in play, and it overrode the Trello card's own wording.

## Decision

- A break (a card that does not link, or a Moon-phase link that fizzles) frees the LOCKED room, because every entry
  leaves the sequence (`CombatEngine._free_locked_moonlight`: `MOONLIGHT_LOCKED` 0, recorded after `SEQUENCE_BROKEN` and
  before the breaking card's `ENTRY_ADDED`). That Moonlight was already spent: nothing is given back.
- The FREE Moonlight (the `MoonlightStatus` stacks) is kept: no `STATUS_EXPIRED` on a break.
- The breaking card starts the new sequence and adds its +1 as usual. A breaking SPENDER is no longer unlit by rule: it
  is played into a fresh sequence with the free Moonlight still there and pays like any spender (lit when free covers its
  cost, the cost locked on its entry). A short one stays unlit, as before.
- Only the end of the turn empties the meter (`_reset_moonlight_meter`: free `STATUS_EXPIRED`, `MOONLIGHT_LOCKED` 0).
- Preview: `PlayOutcomePreview.meter_resets` becomes `breaks_sequence` plus `locked_freed` (the locked amount the break
  frees). The meter no longer fades the whole bar for a breaking card: the silver zone fades with a red edge and the lock
  reads "N → 0", the yellow stays, and the card's own lock / need / ghost preview is drawn as for any play.
- Animation: a break that frees the room drains the silver while the yellow settles down onto the bottom
  (`MoonlightMeter.unlock_seconds`); the whole-bar drain is now the end of the turn only.
- The hand lights a spend clause by FREE Moonlight, unchanged; it is now also right for a breaking spender, so the hand
  and the drag preview agree.
- The Card Lab's simplified rules copy (`tools/card_lab/score.js`) keeps free Moonlight on a break too.
- Onboarding: Obi's `obi_moonlight_meter` lines teach +1 per card incl. replays, room for 10, a Spend card locks what it
  pays while it stays in the sequence, a break frees the locked room (the glowing part stays), the end of the turn empties it. Since 2026-12-29 locking and freeing are taught by the beat
  `obi_first_moonlight_spent` instead, the first time Moonlight is locked.

## Consequences

- A break is cheaper: it costs the replays and the locked room's cards, not the free Moonlight. Breaking on purpose to
  free room for a big spender becomes a real play (free Moonlight carried into a fresh sequence with all 10 of room).
- Balance (card prices, sims) is left to the final balancing PR, as with #198.
- The saved shape is unchanged (the meter lives only inside a fight).
