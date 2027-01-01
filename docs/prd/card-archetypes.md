---
type: Product Requirements Document
title: Card archetypes
description: 'Three builds for the Dreams pool (Moonburst, Glacier, Tempt) plus shared cards: 26 new cards, conditional effects, Recoil, Craving, replaying the sequence, and two changes to existing cards.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-17T15:16:42Z
status: stable
lifecycle: shipped
owner: []
decisions:
  - card-effects-carry-one-condition-with-an-optional-better-number
  - charm-breaks-on-the-turn-of-a-lone-enemy
  - tempt-hits-the-witch-and-a-second-target-at-half
  - recoil-lasts-until-the-next-turn-and-answers-stopped-hits
  - no-once-effects-on-cards
---

# Card archetypes

## Status

Shipped

## Problem

Moonlight and the replayed sequence are the core toy, but the Dreams pool had no clear builds: few engine pieces that belong together, no finishers to build toward and few conditional generators (Trello #48).

## Approach

Three builds, each with enablers, conditional generators, a finisher and an all-or-nothing card, plus shared fillers and links. Designed and scored in the Card Lab first. More casual and less punishing than Slay the Spire. Numbers are a first pass that the owner tunes in the card files; they are not repeated here.

## Requirements

- FR-1 Moonburst: save up Moonlight, then spend it in one big hit.
- FR-2 Glacier: outlast behind block and shields, whose rules do not change. It wins through Recoil and through hits that deal damage equal to the block.
- FR-3 Tempt (was Charm; amended by ADR `tempt-hits-the-witch-and-a-second-target-at-half`): the witch lures the spirit inside an enemy, which rebels against the parasite: a Tempted enemy hits the witch and another enemy (itself when alone), each hit lowered by 50%. Little damage of its own; against a single enemy it makes the enemy hurt itself.
- FR-4 A conditional generator gives a little when its condition fails and beats a plain generator when it holds.
- FR-5 All-or-nothing cards fizzle when unpaid and never hurt the player.
- FR-6 Every effect repeats on every replay; strong repeats cost Moonlight (ADR `no-once-effects-on-cards`).
- FR-7 Recoil, Tempt (both targets at half) and Craving (was Smitten) follow their ADRs. Their words are explained in the card tooltip.
- FR-8 Full Moon resolves the other cards of the sequence once more per payment. A replay it causes never starts another one, and it does not pay with nothing to replay.
- FR-9 Moonfall has a maximum per enemy, and Slumber Party is uncommon.
- FR-10 A card whose cost depends on the previous card says so on the card.

- FR-11 A blocker deck has enough Recoil to live on (Trello #195, 2027-01-01): Weighted Blanket, Bristle Up, Pillow Shove,
  Payback Pillow and Porcupine Dream came in for Midnight Snack, Night Watch, Moonlight Crystal, Deep Sleep and Beauty Sleep;
  Dream Shield pays for Recoil instead of more block, and Crusty Loaf, better than it in every way, is out. The cards that
  left are inactive, not deleted.

| Card | Build | Role |
| --- | --- | --- |
| Hush | moonburst | conditional generator |
| Alarm Clock | moonburst | finisher |
| Counting Breaths | moonburst | link |
| Story Time | moonburst | filler |
| Rooster Call | moonburst | finisher |
| Rude Awakening | moonburst | all or nothing |
| Pinfeather Pillow | glacier | enabler |
| Weighted Blanket | glacier | enabler |
| Bristle Up | glacier | conditional generator |
| Pillow Shove | glacier | scaler |
| Payback Pillow | glacier | scaler |
| Porcupine Dream | glacier | finisher |
| Blanket Fort | glacier | filler |
| Snow Angel | glacier | conditional generator |
| Featherfall | glacier | finisher |
| Pillow Avalanche | glacier | all or nothing |
| Moonstruck Glance | tempt | enabler |
| Puppy Eyes | tempt | conditional generator |
| Heart-shaped Cookie | tempt | conditional generator |
| Sweet Talk | tempt | filler |
| Serenade | tempt | engine |
| Pond Reflection | tempt | answer |
| Jealous Spark | tempt | finisher |
| Masquerade | tempt | all or nothing |
| Broom Swat | shared | filler |
| Shooting Star | shared | conditional generator |
| Moonstep | shared | link |
| Full Moon | shared | all or nothing |

## Non-Goals

- Sleep phases, block that carries over, and one-time or fight-long effects: ideas for familiar abilities or artifacts.
- Changes to reward offers, and hexed versions of the new cards.
- A balance pass with the route sim: the owner runs balancing.

## Success Metrics

- A run can be won by leaning into one build, and each build has a fight it finds hard.

## Open Questions

- How often a build comes together now that the reward pool is about twice as big.
