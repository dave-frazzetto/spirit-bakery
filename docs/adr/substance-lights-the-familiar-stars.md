---
type: Architecture Decision Record
title: Substance lights the familiar stars
description: 'Star charts are paid in an ingredient (StarChartData.currency, Obi: substance) instead of Obols, so stars compete with substance recipes; Obi''s root star unlocks sacrificing a card for mana, gated through WitchPassives.sacrifice_unlocked.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-09T15:57:07Z
status: stable
lifecycle: accepted
deciders: []
---

# Substance lights the familiar stars

## Status

Accepted

## Context

Familiar star charts were paid in Obols (ADR `familiar-star-charts-as-data-and-witch-passives-through-the-combat-request`),
the same currency as bakery upgrades. Substance, the non-spoiling drop from abyss fights (ADR
`substance-as-a-non-spoiling-ingredient-and-rewards-by-tier`), only fed one recipe. The design wants substance to be
what unlocks the familiar's skill tree, so the player has to choose between baking substance pastries and growing
the familiar. It also wants the familiar tree to start by granting a combat verb: sacrificing a hand card for mana
(PRD `static-mana-pool`) is locked until the first node is lit.

## Decision

- `StarChartData.currency: IngredientData` names what a chart's stars cost (Obi's chart: `data/ingredients/substance.tres`).
  `StarData.cost` is an amount of it. `StarChart.check(chart, lit, star_id, held)` compares against `held`;
  `StarChart.held(chart)` reads `GameState.get_ingredient_count(currency.id)` and `StarChart.light` removes the cost
  with `GameState.remove_ingredient`. Obols are no longer spent on stars; they only buy bakery upgrades.
- Substance stays an ingredient in the pantry, so lighting a star and baking Substance Souffle draw on the same stock.
  Stars never spend what tonight's plan sets aside: `StarChart.can_light` / `light` take a `reserved` amount, and the
  spell book's `PlanningPanel` passes its planner's reservations to the chart (`FamiliarStage.set_reserved`), which
  shows and spends only the rest.
- `RunState.witch_passives()` is never null: a run without familiar mods (the prologue) gets empty passives, so
  sacrificing is locked in every dungeon fight, the prologue included.
  The star chart view shows the currency (placeholder coin in the ingredient's colour) and follows
  `EventBus.ingredients_changed`.
- `StarData.unlocks_sacrifice: bool` is a new star effect. `FamiliarModifiers.sacrifice_unlocked` sums it (any lit
  star) and `to_witch_passives()` copies it to `WitchPassives.sacrifice_unlocked` (default false).
- The combat engine gates sacrifice with `sacrifice_unlocked()`: `witch_passives == null` (Combat Test, engine
  tests) is unrestricted; otherwise it is `witch_passives.sacrifice_unlocked`. `can_sacrifice`,
  `legal_actions` (no SACRIFICE), `has_playable_card` (sacrifice mana not counted for the auto end turn), the bot and
  the planner all follow it. The combat scene shows a locked hint on the mana pool instead of the sacrifice preview.
- Obi's root star, Obi's Heart, now only unlocks sacrifice (its +5 max HP is dropped). Star costs are re-scaled to
  substance amounts (placeholders, 2 to 12).

## Consequences

Every dungeon fight passes passives, so a new game starts without sacrificing until Obi's Heart is lit; the first
substance a player earns has a clear first use. The prologue has no sacrifice either; only the Combat Test keeps it
open for testing. Another familiar can be paid in a different ingredient by data only. Substance balance (rewards per fight,
star costs, the souffle recipe) is unasserted placeholder data to tune with play.
