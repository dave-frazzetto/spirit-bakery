---
type: Architecture Decision Record
title: No once effects on cards
description: 'CardEffect.Timing loses ONCE: every card effect repeats on every replay, strong repeats are paid for with Moonlight, and one-time or fight-long effects belong to familiar abilities or artifacts outside the sequence.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-17T14:59:07Z
status: stable
lifecycle: accepted
deciders: []
---

# No once effects on cards

## Status

Accepted. Amends [dream-statuses-and-keywords-in-the-combat-engine](dream-statuses-and-keywords-in-the-combat-engine.md): its `Once` timing is gone, `Afterimage` stays.
Amended by [moonlight-is-a-meter-that-fills-per-resolution-and-spenders-pay-once-when-played](moonlight-is-a-meter-that-fills-per-resolution-and-spenders-pay-once-when-played.md): a spender pays once, when played, and its paid
effect then repeats on every replay. The rule that no card EFFECT is a once effect stands.

## Context

`CardEffect.Timing.ONCE` let an effect skip the replays of its card. No card in the game used it; five planned cards in the Card Lab did. The owner finds it inelegant: replaying the sequence is the core toy, and an exception to it needs its own keyword.

## Decision

- `Timing` is `ALWAYS` or `AFTERIMAGE`. The importer and the Card Lab no longer accept `timing=once`.
- A card effect repeats on every replay. An effect that gets too strong that way costs Moonlight each time, so repeating it is a payoff the player pays for.
- One-time and fight-long effects are not cards. If they come back, they are familiar abilities or artifacts outside the sequence.
- Planned cards: Full Moon and Pillow Avalanche pay on every resolution. Endless Night, Patchwork Moon and Heavy Eyelids are removed.

## Consequences

- One rule for every card: it resolves again whenever the sequence does. Ethereal cards are still the exception, as a card keyword.
- An effect that replays the sequence must not start another such replay, or two copies could loop. The Card Lab simulator follows this rule, and the game has to when Full Moon is built.
