---
type: Architecture Decision Record
title: Effect library as CardEffect resources with source-relative targeting
description: CardEffect is an abstract Resource in core; each effect kind is one subclass script in features/combat/effects; target rules are relative to the effect source so player and enemy share logic.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T13:02:08Z
status: stable
lifecycle: accepted
deciders: []
---

# Effect library as CardEffect resources with source-relative targeting

## Status

Accepted

## Context

SDD 7.6 asks for an effect library where each effect kind is a small script and cards / enemy actions only list effects with values, with identical player and enemy logic. Core data types (cards) must not depend on the combat module.

## Decision

- `CardEffect` (`core/data_types/card_effect.gd`) is an abstract `Resource` with `target: Targeting.Rule`, `apply(ctx: Object)` and `describe()`. Concrete effects live one per script in `features/combat/effects/` and cast `ctx` to the combat module's effect context.
- `Targeting.Rule` is relative to the effect's source: OPPONENT_FRONT / SECOND / BACK / ALL, SELF, ALLY_MOST_DAMAGED, ALLY_ALL, with INHERIT taking the card's or action's rule. Player cards and enemy actions therefore share the same effect scripts. Rules target positions, re-evaluated at every resolution.
- Cards, enemies, enemy actions and encounters are typed `Resource` classes in `core/data_types/`, saved as one `.tres` per item in `data/`.

## Consequences

A new mechanic is one new effect script that designers can then use on any card or enemy. The `ctx: Object` parameter loses static typing at the module boundary; effects cast it once.
