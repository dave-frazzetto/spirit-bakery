---
type: Architecture Decision Record
title: Obi casts the witch's cards through CombatStage.play_cast
description: 'Player card activations no longer lunge the witch: the combat scene asks the CombatStage for a per-kind cast (bolt, ward, sparkles) escalated by the sequence tier; WorldCombatStage plays it with Obi, the Combat Test draws a 2D twin; every tunable is in CastSettings.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-14T10:07:40Z
status: stable
lifecycle: accepted
deciders: []
---

# Obi casts the witch's cards through CombatStage.play_cast

## Status

Accepted

## Context

Playtest 13/12: the witch lunging at every card play read as flat. Card plays should come from Obi, the familiar. The combat feature must not reach into the dungeon feature, and the web build runs the Compatibility renderer.

## Decision

A witch ACTIVATION no longer lunges. The combat scene calls `CombatStage.play_cast(kind, target_slots, tier, duration)` (a no-op in the base class) for every resolution, replays included, with `CardData.kind` (Attack: star bolt per hit enemy, a Sweep fans one per enemy; Defense: Obi spins and a rune ward ring blooms around the witch; Utility: Obi rises and moon sparkles spiral up) and the sequence-length tier of Obi's juice (none, gold glow, flames, fireworks). `WorldCombatStage` plays it with Obi's actor and `CastFx3D` (tweens plus pooled CPUParticles3D, at most 30 particles a burst); the standalone Combat Test draws the same spells from the witch's view with `CastFx2D`. Enemy actions keep the lunge. Durations, colours and sizes live in `data/combat/cast_settings.tres` (`CastSettings`). The Moonlight-counter sparkle path was left out.

## Consequences

Cards read as spells and the sequence tier shows on every cast. Two parallel fx classes (3D and 2D) must be kept in step. The cast is fire and forget on its own tweens, so the existing activation wait is unchanged and the speed button scales the cast duration.
