---
type: Architecture Decision Record
title: Moonlight is a per-turn currency spent through a spend gate
description: 'Moonlight loses its passive damage and block bonus and becomes a per-turn currency: a spend_moonlight gate effect pays on every resolution it can afford, if_paid / paid_bonus effects follow it, Moon-phase charges only when it is the sole link; supersedes the passive-bonus ADRs'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-16T15:36:44Z
status: deprecated
lifecycle: superseded
superseded_by: moonlight-is-a-meter-that-fills-per-resolution-and-spenders-pay-once-when-played
deciders: []
---

> Superseded by `moonlight-is-a-meter-that-fills-per-resolution-and-spenders-pay-once-when-played`: Moonlight is a meter
> that fills by 1 per resolution, and a spender pays once, when played.

# Moonlight is a per-turn currency spent through a spend gate

## Status

Accepted (played on the `slice-66-moonlight-currency` preview, then merged). Supersedes
`moonlight-is-a-witch-status-read-live-through-one-damage-pipeline` (the passive bonus part),
`moonlight-also-adds-to-the-block-the-witch-gains` and amends `moon-phase-pays-once-when-the-next-card-is-played`.

## Context

Moonlight added +1 per stack to every hit and block gain, and every play replays the whole sequence, so cheap generators
multiplied and two payoffs grew quadratically. The owner wants Moonlight to be the engine's currency instead (PRD
`moonlight-currency`). The engine already had one spend: Eclipse's `halve_health` checked and spent Moonlight itself.

## Decision

- Moonlight stays a witch status (expires at the end of her turn), with no passive effect: `DamageCalc` and block gain no
  longer read it; card text and live notes no longer mention it.
- One generic gate effect, `spend_moonlight(cost | all)`, pays through `EffectContext.spend_moonlight` on every resolution
  it can afford and records whether it paid in the resolution's context (with the amount spent). Effects after it in the
  card's list can be `if_paid` (only when the gate paid: ACTIVATE) or carry a `paid_bonus` added to their own number when
  it paid (EMPOWER, one hit / one block gain, not a second one). A spend-all gate spends the whole pool and later effects
  scale by the amount spent (counter `SPENT`). No per-sequence payment limit and no spend cap exist.
- New effects for the archetype answers: `strip_shield(count)` (removes shield charges from the aimed enemy) and
  `cleanse()` (removes the witch's debuffs). Existing effects gain small fields where a card needs them (a max on gained
  Moonlight, a cap on Shield, a cap on R.E.M.'s extra hits, Kiss doubling per payment).
- Moon-phase is charged only when it is the sole link between the previous card and the next.
- A `hidden` card flag keeps the plain prologue copies out of every card list and the reward pool.
- Bots and the play preview need no special knowledge: they play on engine clones, where the gate spends for real.

## Consequences

- Every Moonlight card's value is set by the spenders a deck has; the passive snowball and the quadratic payoffs are gone.
- Card text grows a "Spend N:" clause; the scene lights it when payable (`would_pay` from live info).
- The old Moonlight tests, glossary text and docs (SDD 6 FR-9, the combat README, CLAUDE.md) change on the branch.
- Numbers are placeholders; balance is the owner's hand tuning after playtesting the preview build.
