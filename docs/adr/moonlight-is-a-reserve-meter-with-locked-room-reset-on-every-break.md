---
type: Architecture Decision Record
title: Moonlight is a reserve meter with locked room reset on every break
description: The Moonlight meter holds 10, free plus locked; a spender or Moon-phase link pays from free Moonlight and its cost stays locked while its card is in the sequence; every break and the end of the turn empty the meter; supersedes the cap-15 meter that survived breaks
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T16:14:22Z
status: stable
lifecycle: accepted
deciders: []
---

# Moonlight is a reserve meter with locked room reset on every break

## Status

Accepted. Supersedes the meter rules of `moonlight-is-a-meter-that-fills-per-resolution-and-spenders-pay-once-when-played`
(cap 15, the meter survives a break, a payment simply subtracts); keeps `moonlight-spenders-pay-when-played` (a spender
pays once, when played, before the replay, and stays lit or unlit). PRD `new-moonlight-meter`; Trello card 91
"moonlight becomes an irrelevant resource when sequences become 3+ long".

Amended: the reset on every break is superseded by `moonlight-break-frees-the-locked-room-and-keeps-the-free-moonlight`
(a break frees the locked room and keeps the free Moonlight; only the end of the turn empties the meter). The rest stands.

## Context

Moonlight fills per card fired, replays included: a chain of 3 makes 6, a chain of 4 makes 10. Spenders pay once. From
3 cards on the meter refilled faster than anything spent it: everything was lit and nobody looked at the meter.
Paying on every trigger was considered and dropped: the player would have had to simulate the replays to plan.

## Decision

- The meter holds `CombatSettings.moonlight_cap` = 10 (was 15), FREE plus LOCKED. Gain is unchanged (+1 per resolution
  of a player card, replays included; Blaze star at turn start); a gain with no room left is lost
  (`CombatEvent.MOONLIGHT_WASTED`).
- A payment (a spender's gate in `_pay_spend_gate`, a Moon-phase link in `play_card`, the gate's fallback in
  `SpendMoonlightEffect`) goes through `CombatEngine.spend_moonlight`: with enough FREE Moonlight the cost moves from free
  (the `MoonlightStatus` stacks, still `moonlight()`) to `CombatEngine.moonlight_locked`, and onto the paying entry's
  `SequenceEntry.locked`; `MOONLIGHT_LOCKED` (amount = locked now) follows the free drop. Locked Moonlight never pays.
  The Moonlight itself is spent; what stays locked is its room.
- Every sequence break restarts the meter at zero (`_reset_moonlight_meter`: free and locked gone) BEFORE the breaking
  card enters: it starts the new sequence and adds its +1; a breaking spender finds nothing to pay and is unlit. A
  Moon-phase link that cannot be paid fizzles and breaks the same way. The end of the turn empties the meter the same way.
- A card leaving the sequence frees the room its entry locked (`_discard_entries`), its Moonlight is not given back.
  Today a card only leaves on a break or a clear (an Ethereal entry stays in the sequence and skips replays), so the
  meter is already empty then: the bookkeeping is kept for a future single-card exit.
- `clone()` copies `moonlight_locked` and every entry's `locked`, so drag previews and bots agree with the real play.
- The hand lights a spend clause by FREE Moonlight only (the live info is unchanged: `moonlight` is free). A card that
  would break the sequence is still lit by the free amount; the drag / hover preview tells the truth (the bar faded,
  "resets", the gate unlit), so the hand does not run a link check per card on every refresh.
- The view: `CombatViewState.moonlight_locked` follows `MOONLIGHT_LOCKED`; `MoonlightMeter` draws a notch per unit and
  three zones (locked matte silver with a lock glyph, free yellow, empty track), the free number, "/ N" (the cap minus
  locked) and the locked amount beside a lock; changes in one frame are read together, so a payment turns the bottom of
  the yellow silver with a clunk (`CombatSfx.Sound.LOCK`), a reset drains the whole bar, a lost gain shakes "/ N". The
  play preview (`PlayOutcomePreview.moonlight_locked_by_play`, `moonlight_needed`, `meter_resets`) draws the slice a held
  card would lock hatched ("→ 1 / 4"), a line at the height it needs ("needs 6"), or the whole bar faded ("resets").

## Consequences

- One sequence has 10 Moonlight to share: a 6 and a 3, two 5s, never two 6s. Which spenders get it is the decision.
  Short chains are unchanged (1 Moonlight on the second card, 3 on the third); from 4 cards on the meter is a budget.
- A break now loses the replays AND all the Moonlight: watch whether it feels too punishing.
- No card cost changes here: a spend cost above the room left can never be lit (Full Moon asks 9). The card prices,
  the Card Lab's METER curve and the route / combat sims are retuned in the final balancing pass.
- The saved shape is unchanged (the meter lives only inside a fight).
