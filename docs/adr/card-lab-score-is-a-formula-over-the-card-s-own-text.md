---
type: Architecture Decision Record
title: Card Lab score is a formula over the card's own text
description: SCORE is a sum over what is written on the card, times prices set by sliders, not the result of simulated fights; the simulation stays as a separate Test fights column that never changes SCORE.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-17T14:25:06Z
status: stable
lifecycle: accepted
deciders: []
---

# Card Lab score is a formula over the card's own text

## Status

Accepted. Amended for the Moonlight meter (PRD `new-moonlight-meter`): Moonlight is no longer priced, a spend is bought once.

## Context

The first SCORE came from simulated fights: a card's points depended on a sample deck, the enemies and how well the simulator played. Scores could not be checked by hand, and changing one card could move another card's score. The owner asked for a score based on the card's characteristics and a set of parameters, with a price for each ability and for expensive cards that replay cheaper ones, kept simple for a first balancing pass.

## Decision

- `scoreLines()` in `tools/card_lab/score.js` reads a card's effects and flags and returns the lines of a sum. Every line says where its points come from, and SCORE is their total.
- Prices and assumptions are sliders (`SETTINGS`). Assumptions too small for a slider are constants above the function and are spelled out in the line that uses them.
- Cheap cards count more than once, because the cards after them replay them. A card earns points for each cheaper card it can follow with 3 mana.
- "Nothing paid" and "All paid" show the same sum with every payment and condition failing or succeeding.
- Moonlight (ADR `moonlight-is-a-meter-that-fills-per-resolution-and-spenders-pay-once-when-played`) has no price: the meter fills by itself. A spend is bought once, when the card is played, with the chance that a chain reaches the first card that sees enough (a clean chain shows 0, 2, 5, 9, 14; one slider sets the chance of each further card); the paid effects then count on every replay like the rest of the card.
  > Amended 2026-12-25 for the reserve meter (cap 10, a paid cost stays locked, a break keeps the free Moonlight; ADR
  > `moonlight-break-frees-the-locked-room-and-keeps-the-free-moonlight`): the chance to pay walks every chain of a turn
  > of up to five cards, each card after the first linking at the slider's chance (a link adds its place in the
  > sequence, a break adds 1 and keeps the meter), and is weighted by the measured share of turns that reach that card
  > (`REACH` in `score.js`, from the combat sim). The slider now reads "the next card links". A Moon-phase link costs
  > 0.85 points per Moonlight (was 0.5), re-derived from the same chances; see `docs/balance/combat.md`.
- The simulation stays as the "Test fights" column, a second opinion that never changes SCORE. The starting prices were set so that both rank the cards in a similar order.

## Consequences

- A score changes only when that card or a slider changes, and anyone can check it by hand.
- The formula cannot see combinations between cards. A large gap between SCORE and Test fights points to a card worth playtesting.
- A new effect needs a line in `scoreLines()`, or it scores nothing.
