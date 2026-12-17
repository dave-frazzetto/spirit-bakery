---
type: Architecture Decision Record
title: The level-up offer is revealed on the picker's own cards with 2D effects and one 3D flight
description: LevelReveal animates the RewardPicker's own card nodes inside a crystal ball; all effects are 2D CPU particles and one 3D viewport runs only while a rare card flies; a Music bus is added, no ducking.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-17T12:56:16Z
status: stable
lifecycle: accepted
deciders: []
---

# The level-up offer is revealed on the picker's own cards with 2D effects and one 3D flight

## Status

Accepted

## Context

The level-up reveal (PRD `level-up-crystal-ball-reveal`, Trello card 49) puts a ritual between "Level up!" and the
3-card offer. The design had the reveal hand three finished cards over to the old `RewardPicker`, a panel that builds its
own `CardView`s: the glows would end and the cards jump at the best moment. It also asked for two always-on transparent 3D
viewports for particles and for ducking the dungeon music. The project has never drawn 3D over the UI, nothing is measured
on phones, the web build uses the Compatibility renderer, and the dungeon has no music (the bus layout had only SFX).

## Decision

- `LevelReveal` (`features/dungeon/ui/level_reveal.tscn`) is the one screen of a level-up offer and contains the
  `RewardPicker`. The picker owns the real cards (`RewardCard`: a `CardView` and a back in one slot); the reveal turns over
  those same nodes, so there is no handover. The old panel, title and dim are gone. The picker deals closed and is opened
  after the last flip; the choice, skip, reroll signals and `_offer_on_screen` are unchanged.
- The order and the steps of a reveal are node-free (`LevelRevealPlan`), every number is in `LevelRevealSettings`.
- Effects are 2D (`CPUParticles2D`, shaders) behind and in front of the cards. One 3D viewport exists for the rare card's
  flight, which needs true perspective, and renders only while a card flies.
- A Music bus joins the layout for the ambient loop. Ducking is not built while there is nothing to duck.
- `DungeonRun.instant` skips the reveal, so playthrough tests stay fast; the sequence has its own integration test.

## Consequences

- The offer is always saved and shown in ascending rarity; a resumed offer lies face up with no reveal.
- Anything that shows an offer goes through `LevelReveal`; the picker has no background of its own.
- When the dungeon gets music on the Music bus, the ducking has to be added then.
