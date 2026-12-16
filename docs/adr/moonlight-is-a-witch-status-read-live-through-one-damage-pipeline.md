---
type: Architecture Decision Record
title: Moonlight is a witch status read live through one damage pipeline
description: 'Moonlight is a stacking witch status that DamageCalc adds to the base of every hit on an enemy, inside one pipeline: base + Moonlight + flat, x card multiplier, x Sequence Might, x Weak, rounded once (SDD 6 FR-9..FR-12).'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-13T12:49:16Z
status: deprecated
lifecycle: superseded
superseded_by: moonlight-is-a-per-turn-currency-spent-through-a-spend-gate
deciders: []
---

> Superseded by `moonlight-is-a-per-turn-currency-spent-through-a-spend-gate`: Moonlight is no longer read by DamageCalc; the rest of the pipeline order still holds.

# Moonlight is a witch status read live through one damage pipeline

## Status

Accepted

## Context

The Dreams cards revolve around one resource, Moonlight, that makes every hit of the turn stronger, including the replays of the sequence (PRD `dreams-card-pool`, SDD `SDDs/6_dreams_card_pool.md`, FR-9..FR-12). Damage was computed in several places (card effect, status hooks, Sequence Might, previews, intent text) in an order nobody could state.

## Decision

- Moonlight is a stacking `MoonlightStatus` on the witch (template `CombatSettings.moonlight`, `data/statuses/moonlight.tres`). Engine API: `moonlight()`, `gain_moonlight(n, entry)` (normal status path), `spend_moonlight(n, entry)` (false and nothing spent when short); optional `CombatSettings.moonlight_cap` (0 = off). It is cleared by the ordinary end-of-turn expiry.
- `DamageCalc.hit(engine, source, target, base, multiplier)` is the single damage pipeline for every hit and for `intent_damage`: (base + Moonlight (witch hits on enemies only, read live at each hit) + flat bonuses: attack bonus and flat statuses) x card multiplier x Sequence Might (the witch hitting someone else) x Weak, rounded once (down while Weak applies, else to the nearest), then the target's `modify_incoming`, then block by the caller.
- Moonlight never adds to self-damage. (Amended by ADR `moonlight-also-adds-to-the-block-the-witch-gains`: it now adds +1 per stack to every block the witch gains, so "never to block" no longer holds.) Card effects reach it through `EffectContext` (`moonlight()`, `gain_moonlight`, `spend_moonlight`, `lose_health`) and the counters `MOONLIGHT`, `LIVING_ENEMY`, `SEQUENCE_POSITION`.

## Consequences

- Because Moonlight is read live, a replay hits harder when Moonlight was gained after the first resolution, which is the design.
- Previews and card text call the same pipeline (`CardData.get_live_rules_text`, `get_live_formula`), so what the card shows is what it deals before Sequence Might and Weak.
- Alternative rejected: Moonlight as a per-hit buff stored on each entry, which would not combine with replays.
