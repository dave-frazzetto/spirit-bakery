---
type: Architecture Decision Record
title: Moonlight spenders pay when played
description: A spender pays its Moonlight cost when it is played, from the meter as shown, before the replay; its cost is a moon glyph and number in the rules text instead of Spend N and the art badge
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-18T11:20:12Z
status: stable
lifecycle: accepted
deciders: []
---

# Moonlight spenders pay when played

## Status

Accepted. Amends `moonlight-is-a-meter-that-fills-per-resolution-and-spenders-pay-once-when-played` (when the payment
happens, and how the cost is shown). PRD `new-moonlight-meter` FR-4, FR-22.
Still in force under `moonlight-is-a-reserve-meter-with-locked-room-reset-on-every-break`: the payment now moves the
cost from free to locked Moonlight.

## Context

A spender paid on its first resolution, which comes after the whole sequence before it has replayed and filled the meter
further. The number the player saw on the meter when playing the card was not the number that decided: hard to follow
(owner, 2026-12-18). The cost also sat in a badge on the art and again as "Spend N:" in the text.

## Decision

- A spender pays when it is played: in `CombatEngine.play_card`, right after its entry joins the sequence (after a
  possible break and a Moon-phase link payment) and before the replay (`_pay_spend_gate`). The meter as it is then
  decides: enough = cost subtracted, entry lit for good; short = unlit for good. `GATE_RESOLVED` is recorded there.
- `SpendMoonlightEffect` only reads the stored state on every resolution (and still pays on the first resolution for an
  entry nobody paid at play time).
- On the card the cost is written like a mana symbol: a moon glyph and the number open the clause, "(moon)2: Draw 2
  cards" (`assets/art/ui/moon_glyph.png`, built by `tools/art/build_moon_glyph.gd`, tinted gold or grey). The badge on
  the art is removed. Plain text (logs, tests, tooltips) keeps "Spend N:".

Rejected: keeping the first-resolution payment and showing a forecast of the meter (the forecast is what was hard to
read); a glyph with the number inside it (the crescent has no room, and a number after it reads at any size).

## Consequences

- The meter a card sees in a clean chain from empty is 0, 1, 3, 6, 10, then the cap (was 0, 2, 5, 9, 14): spenders get
  a little harder to light; the Card Lab score and sim follow.
- The peeking hand no longer shows the Moonlight cost (it was in the art badge); the raised card shows it in its text.
