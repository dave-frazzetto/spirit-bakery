---
type: Product Requirements Document
title: Nightmare build
description: 'A fourth card build for the Dreams pool: Poison that ticks on an enemy when its turn starts and Bleed that costs health per hit, stacked by replays; 8 cards, two new effects and Card Lab support.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T13:20:36Z
status: draft
lifecycle: draft
owner: []
decisions:
  - poison-ticks-on-an-enemy-when-its-turn-starts-and-bleed-costs-health-per-hit
  - weak-and-frail-share-one-percentstatus-poison-ticks-at-the-end-of-the-witch-s-turn-ignoring-block
  - no-once-effects-on-cards
  - card-effects-carry-one-condition-with-an-optional-better-number
---

# Nightmare build

## Status

Draft

## Problem

The Dreams pool has three builds: Moonburst, Glacier and Tempt. Poison existed only on the enemy side (the Hex Moth
poisons the witch), and there was no way to hurt an enemy through its block and shields over a turn. The owner asked
for bleed and poison cards: a fourth build that rewards long sequences differently from Moonburst's big spends.

## Approach

Statuses still last one turn (SDD 6 FR-7), so Poison on an enemy is a burst at the start of its turn, and Bleed makes
every later hit of the turn hurt more. Both are built up by the replayed sequence: a card first in a sequence of four
applies its Poison four times. Same shape as the other builds (fillers, an enabler, a conditional, finishers, an all or
nothing), designed and scored in the Card Lab. Numbers are a first pass that the owner tunes in the card files.

## Requirements

- FR-1 Poison on an enemy ticks at the start of its turn, before it acts or sleeps: it loses its stacks in health,
  ignoring block and Shield, so lethal Poison stops the attack. Then it ends with that turn. The witch's Poison is
  unchanged (it ticks at the end of her turn). ADR `poison-ticks-on-an-enemy-when-its-turn-starts-and-bleed-costs-health-per-hit`.
- FR-2 Bleed (`data/statuses/bleed.tres`, max 6): each hit a damage effect lands on the bleeding combatant also costs it
  its stacks in health, ignoring block and Shield, even when a shield charge eats the hit. A Bleed kill counts as the
  card's kill. It ends with its owner's turn.
- FR-3 A condition may swap the stacks of an applied status ("Inflict 1 Poison. With 3+ cards in the sequence, inflict 5
  instead"), and a paid spend gate adds its bonus.
- FR-4 `multiply_status` multiplies a status's stacks on the target, adding at most `max_added` per resolution, so a
  lit card replayed again and again grows it a bounded amount (the Moonfall cap pattern).
- FR-5 `burst_status` makes the target lose its stacks times `factor` now, ignoring block and Shield; the status ends.
- FR-6 The Card Lab scores Poison and Bleed with their own price sliders, knows the two new effects, and its test fights
  play Poison and Bleed (and a Nightmare deck).
- FR-7 Status damage keeps the status's name in the combat popups and log ("Bleed -2", "Poison -5").

| Card | Rarity | Cost | Role | Text |
| --- | --- | --- | --- | --- |
| Nightshade Tea | common | 0 | filler | Inflict 2 Poison |
| Pricking Thorn | common | 1 | filler | Deal 2 damage. Inflict 1 Bleed |
| Spindle Prick | common | 1 | enabler | Inflict 1 Poison. Afterimage: inflict 2 Poison |
| Bad Dream | uncommon | 2 | conditional | Inflict 1 Poison. With 3+ cards in the sequence, inflict 5 instead |
| Rose Briar | common | 2 | filler | Sweep. Deal 1 damage and inflict 1 Bleed to every enemy |
| Thousand Cuts | uncommon | 2 | finisher | Deal 2 damage (1 + cards in the sequence) times, max 5 hits |
| Nightmare Bloom | uncommon | 1 | scaler | Spend 4: double the enemy's Poison (max +10) |
| Restless Night | rare | 3 | all or nothing | Spend 6: the enemy loses three times its Poison now, then its Poison ends |

## Non-Goals

- Poison or Bleed that lasts more than one turn, or decays over turns: every status keeps the one-turn rule.
- New enemies that use Bleed, or Bleed on the witch from enemy actions.
- Hexed versions of the new cards, and a route-sim balance pass (the owner runs balancing).
- Special art or effects for the new statuses beyond a placeholder badge.

## Success Metrics

- A run can lean into Nightmare and win, and it has a natural answer to shielded enemies (Shell Beetle, Lantern Wisp).
- In the Card Lab the new cards score inside the range of existing cards of the same rarity.

## Open Questions

- Whether the Moth's Poison, which a Tempted moth now splits onto another enemy that really ticks, needs retuning.
- Whether Bleed's cap of 6 is right once the sims run.
