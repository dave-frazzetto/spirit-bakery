---
type: Architecture Decision Record
title: Cards target the front enemy or every enemy with Sweep
description: Player cards hit the front enemy, or all enemies with the Sweep keyword (CardData.sweep); no back or second targets on cards; Sleep and Charm get Sweep only at cost 4; engine target rules stay for enemy actions
tags: [combat, cards, dream-deck]
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T19:51:10Z
status: stable
lifecycle: accepted
deciders: []
---

# Cards target the front enemy or every enemy with Sweep

## Status

Accepted

## Context

The first dream deck cards aimed at several positions (front, back, all enemies). The owner wants snappier combat
with fewer things to read per card. Every play already replays the whole sequence, so a card's target is read many
times per turn; positional targets made each replay harder to predict. Sleep and Charm on every enemy at once lock
whole fights, so wide control must stay rare.

## Decision

> **Refined by [each-play-aims-the-whole-replay-at-one-enemy](each-play-aims-the-whole-replay-at-one-enemy.md):**
> "front enemy" below now means the **aimed enemy** (every play may aim the whole replay at a living enemy; the aim
> starts on and falls back to the front enemy). Deep Slumber and Mass Somnambulism are no longer Sweep: rare, cost 3,
> Sleep 2 / Charm 2. The data test is now `test_cards_target_only_the_aimed_enemy_or_sweep`.

- A player card hits the **front enemy**, or **every enemy** when it has the **Sweep** keyword (`CardData.sweep`,
  shown as "Sweep" in the rules text, importer column `sweep`). `CardData.effective_target_rule()` gives
  `OPPONENT_ALL` for Sweep cards and is what `SequenceEntry.default_rule()` uses for player entries.
- Cards (and their effects) use only `INHERIT`, `SELF` (block, draw, self-damage) or `OPPONENT_FRONT`; a data test
  (`test_cards_target_only_the_front_enemy_or_sweep`) keeps it so.
- Sleep and Charm get Sweep only on very expensive cards: Deep Slumber and Mass Somnambulism cost 4, so reaching them
  needs a sacrifice or a Wildcard reset. Counting Sheep and Lead Astray lost their back-enemy target (Counting Sheep:
  Once draw 1, Afterimage Sleep 1; Lead Astray: cost 2, Once Charm 2).
- The engine's target rules (`Targeting.Rule`) stay as they are: enemy actions still use allies, the back enemy
  and so on.

## Consequences

- Cards read faster and the drag preview is easier to predict; the Warden Cyst (shields the enemy in front) and
  back-row support enemies are now answered by killing the front enemy faster or by Sweep, not by sniping.
- Fewer tactical options for single-target control of back-row enemies; Sweep damage cards (Nightcap, Marionette
  Dance) are the answer to groups.
- Removing positional targets from the engine is possible later if no enemy needs them.
