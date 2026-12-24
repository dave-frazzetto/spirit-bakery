---
type: Architecture Decision Record
title: Moonlight is a meter that fills per resolution and spenders pay once when played
description: Moonlight fills by 1 per player card resolution and no card generates it; a spender pays once, on its first resolution, and the result is stored on its sequence entry for every replay; supersedes the per-resolution spend gate
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-17T20:05:20Z
status: stable
lifecycle: accepted
deciders: []
---

# Moonlight is a meter that fills per resolution and spenders pay once when played

## Status

Accepted. Supersedes `moonlight-is-a-per-turn-currency-spent-through-a-spend-gate`; amends
`no-once-effects-on-cards` (a strong repeat is paid for once, not each time). PRD `new-moonlight-meter`.
Its meter rules (cap 15, the meter survives a break, a payment subtracts) are superseded by
`moonlight-is-a-reserve-meter-with-locked-room-reset-on-every-break` (cap 10, payments lock their room, every break
empties the meter).

## Context

As a currency made by cards and paid on every resolution, Moonlight could not be followed: a replay both made and spent
it many times. Playtest 2026-12-17: the player ignored it.

## Decision

- The meter stays the `MoonlightStatus` stacks on the witch. The engine adds 1 after each resolution of a player entry
  (replays and echoes included), up to `CombatSettings.moonlight_cap`. No card effect adds to it; Blaze does.
- `SpendMoonlightEffect` has a fixed cost and pays only on the entry's first resolution. The result (evaluated, paid) lives on the
  `SequenceEntry`; replays read it. It always pays when it can: nothing checks whether the paid effect is useful now.
- One gate per card, so one lit or unlit state: a merge of two spenders sums their costs into one gate.
- Bonuses that scaled with the amount spent scale with the cards in the sequence instead.

Rejected: paying on every replay (the old rule, unreadable), retrying an unlit card on replays (its state would be a
forecast, not a fact), and two separate payments on merged cards (needs a half-lit state).

## Consequences

- A lit spender early in the chain is worth more than one at the end, but sees a lower meter.
- The meter a card sees in a clean chain is 0, 2, 5, 9, 14, which is what spend costs are set against.
- Previews and bots need no special rule: they play on engine clones, so the entry's paid state must be cloned too.
