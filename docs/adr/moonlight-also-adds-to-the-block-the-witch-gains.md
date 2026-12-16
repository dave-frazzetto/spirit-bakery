---
type: Architecture Decision Record
title: Moonlight also adds to the block the witch gains
description: 'Amends the Moonlight ADR: +1 per stack to every block the witch gains (once per gain, before Frail, enemies never), block cards show live numbers.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-16T07:52:04Z
status: deprecated
lifecycle: superseded
superseded_by: moonlight-is-a-per-turn-currency-spent-through-a-spend-gate
deciders: []
---

> Superseded by `moonlight-is-a-per-turn-currency-spent-through-a-spend-gate`: Moonlight no longer adds to block.

# Moonlight also adds to the block the witch gains

## Status

Accepted

## Context

ADR `moonlight-is-a-witch-status-read-live-through-one-damage-pipeline` made Moonlight boost only the hits the witch deals to enemies and never block. Defense cards then had no use for the Moonlight build; the designer wants Moonlight to protect as well (the card Moon Protection).

## Decision

- Moonlight adds +1 per stack to every block the WITCH gains, once per `gain_block` call (so once per `BlockEffect` application, on top of its total), read live (replays re-read it). The start Block passive goes through the same path.
- Order: base block, plus Moonlight, THEN Frail (product of the gainer's block factors), rounded down while Frail applies. One formula, `DamageCalc.block_gain(gainer, amount, moonlight)`, called by `EffectContext.gain_block` with `engine.moonlight()` only when the gainer is the witch.
- Enemies' block and the `intent_block` forecast are unchanged (no Moonlight).
- Block cards show live numbers: `BlockEffect.live_text` and `live_formula` ("Block now" in the tooltip) with `CombatEngine.live_info` carrying the witch's Frail `block_factor`.
- Self-damage still gets no Moonlight. This amends the "never adds to block" line of the earlier ADR; its damage order is unchanged.

## Consequences

- Moonlight is worth more on defense and on turn 1 (a Blaze Moonlight before the start Block passive adds to it; accepted).
- Hand-text and tooltips for block change with Moonlight, like damage cards.
