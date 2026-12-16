---
type: Architecture Decision Record
title: Moon-phase pays once when the next card is played
description: A card played right after a Moon-phase card pays its Moonlight once at play time; short, the link fizzles and that card starts a new sequence alone.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-14T09:58:38Z
status: stable
lifecycle: accepted
deciders: []
---

> Amended by `moonlight-is-a-per-turn-currency-spent-through-a-spend-gate`: Moon-phase charges only when it is the sole link.

# Moon-phase pays once when the next card is played

## Status

Accepted

## Context

Moon-phase paid its Moonlight after each resolution with a later entry, on every replay, and the next card resolved even when the link could not be paid. Playtest feedback 13/12/2026: hard to read and punishing.

## Decision

The card played right after a Moon-phase card pays the Moon-phase cost once, at play time, before anything resolves. Enough Moonlight: the link holds and later replays do not charge. Short: MOON_PHASE_FIZZLED, the old sequence breaks with no replay, and the card starts a new sequence alone (resolves once). `CombatEngine.would_extend` / `moon_phase_short` carry the rule to previews, bots and views.

## Consequences

Previews show BREAKS when short. Moon-phase cost is up front, so Waning Moon is 3. `PlayOutcomePreview.breaks_after` is removed.