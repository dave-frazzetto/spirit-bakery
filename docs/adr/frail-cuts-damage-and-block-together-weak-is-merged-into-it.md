---
type: Architecture Decision Record
title: Frail cuts damage and block together; Weak is merged into it
description: Weak (-10% damage per stack) and Frail (-10% block gained per stack) become one status, Frail, that cuts both numbers; everything that granted Weak grants Frail, the PercentStatus script and its stat setting are replaced by FrailStatus
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T14:00:00Z
status: stable
lifecycle: accepted
deciders: []
---

# Frail cuts damage and block together; Weak is merged into it

## Status

Accepted. Supersedes the Weak / Frail split of `weak-and-frail-share-one-percentstatus-poison-ticks-at-the-end-of-the-witch-s-turn-ignoring-block`
(Poison's end-of-turn tick from that ADR is unchanged).

## Context

Weak and Frail were two `.tres` of one `PercentStatus` script, each cutting one stat (damage dealt or block gained) by 10% per stack.
Two nearly identical debuffs asked the player to learn two words for one idea, and cards and enemies that applied one of them
could not express "this enemy is worn down".

## Decision

- One status, **Frail**: per stack its owner deals `percent_per_stack`% less damage (direct hits only, applied last in the damage
  order, rounded down) and gains `percent_per_stack`% less block (rounded down), both floored at 0, until the end of its owner's
  turn. The hooks `StatusEffect.damage_factor()` and `block_factor()` are unchanged; `FrailStatus` returns the same factor from both.
- `PercentStatus` (and its `stat` setting) is renamed `FrailStatus` and loses the stat; `data/statuses/weak.tres` is deleted.
- Everything that granted Weak grants Frail instead, with the same stacks: the card Waning Moon (and its hexed copy) and the
  Hex Moth's Hex Dust. The Hex Moth now frails with both its actions.
- Text follows: the status and glossary descriptions, Tempt's text (Frail and Poison it inflicts land on both at 50%), the Hex
  Moth's trait note, comments, the combat README and CLAUDE.md. The Card Lab's simulator treats Frail as a damage cut on enemies
  and still leaves enemy block out.
- `DamageCalc.weak_factor` is `DamageCalc.damage_factor`, the twin of `block_factor`.

## Consequences

- A Frail enemy hits softer and also gains less block (its own and a Tank ally's), so it is a stronger debuff than either was
  alone. Hex Moth fights and the route sim should be re-checked; no number was changed here.
- Saved runs hold no statuses (a fight is not saved), so no save version bump.
