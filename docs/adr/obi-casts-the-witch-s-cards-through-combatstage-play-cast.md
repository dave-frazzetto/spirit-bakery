---
type: Architecture Decision Record
title: Obi casts the witch's cards through CombatStage.play_cast
description: 'Player card activations no longer lunge the witch: the combat scene asks the CombatStage for a per-kind cast (Obi body language, ward) escalated by the sequence tier; the card itself flies in the combat scene (amended); WorldCombatStage plays it with Obi, the Combat Test draws a 2D twin; every tunable is in CastSettings.'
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

Amended 2026-12-18 (SDD 9 slice 2, card flights): the card itself now flies (a `CardFlightLayer` in the combat scene, planned by the node-free `CardFlightPlan`, tunables in `CardFlightSettings`), and replaces the star bolt and the sparkle spiral; `CastFx3D` / `CastFx2D` lose both and keep Obi's body language, the ward and the tier effects. `play_cast` gained a `landing_delay` so the ward blooms when the card lands. The `CastSettings` bolt and sparkle fields are gone.

Amended 2026-12-27: in the world the ward, the tier glow, the flames and the fireworks are hard-stepped pixel strips
([platform effects](platform-effects-are-hard-stepped-pixel-strips.md)); the ward no longer takes some of the tier's colour. The Combat
Test's 2D twin keeps the soft look.

## Context

Playtest 13/12: the witch lunging at every card play read as flat. Card plays should come from Obi, the familiar. The combat feature must not reach into the dungeon feature, and the web build runs the Compatibility renderer.

## Decision

A witch ACTIVATION no longer lunges. The combat scene calls `CombatStage.play_cast(kind, target_slots, tier, duration)` (a no-op in the base class) for every resolution, replays included, with `CardData.kind` (Attack: Obi bobs towards the target; Defense: Obi spins and a rune ward ring blooms around the witch; Utility: Obi rises; the flying card, one per activation, is the combat scene's own 2D layer, see the amendment above) and the sequence-length tier of Obi's juice (none, gold glow, flames, fireworks). `WorldCombatStage` plays it with Obi's actor and `CastFx3D` (tweens plus pooled CPUParticles3D, at most 30 particles a burst); the standalone Combat Test draws the same spells from the witch's view with `CastFx2D`. Enemy actions keep the lunge. Durations, colours and sizes live in `data/combat/cast_settings.tres` (`CastSettings`). The Moonlight-counter sparkle path was left out.

## Consequences

Cards read as spells and the sequence tier shows on every cast. Two parallel fx classes (3D and 2D) must be kept in step. The cast is fire and forget on its own tweens, so the existing activation wait is unchanged and the speed button scales the cast duration.
