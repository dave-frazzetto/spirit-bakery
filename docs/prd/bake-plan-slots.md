---
type: Product Requirements Document
title: Bake plan slots
description: 'The spell book''s plan screen: two pages (recipes with per-pastry ingredients, price and how many can be made; the recipe slots with minus and plus over a faint cauldron), a pantry strip under the book with hover highlights, the plan''s totals and Start baking; the Second Oven adds a slot'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T19:10:18Z
status: draft
lifecycle: draft
owner: []
decisions: [the-bake-plan-is-recipe-slots-with-counts, the-spell-book-lists-recipes-by-selling-price-sorted-in-the-view]
---

# Bake plan slots

## Status

Draft (implemented: card sections 1, 2 and 7; Pastry Time plays one bake per slot, PRD `pastry-time-heat-and-stir`).

> 2026-12-25: each slot of the plan is one bake at the cauldron, baked or jinxed, with no bonus pastries (PRD
> `pastry-time-heat-and-stir`); the grade bonus and the timing bars once named here are gone.

## Problem

Trello card "Balance amounts and prices of pastries" (agreed 2026-12-24): the baking plan had too many things at once
(night time slots, batches, yields, prices) and the recipe UI no longer showed what a pastry earns. Time slots only
existed so players could not bake without limit; what comes out of the dungeon is the limit now.

## Approach

The plan is a few recipe slots, each a recipe and a pastry count, built on an open spell book: recipes on the left page,
slots on the right page over a faint cauldron, the pantry under the book.

## Requirements

- FR-1 The plan: no time slots, no batches. It is `BakerySettings.plan_slots` (3) recipe slots, plus
  `BakeryUpgrade.extra_plan_slots` of every owned upgrade (`DayCycle.plan_slots()`). Each slot holds one recipe with a
  minus and a plus; one plus is one pastry and takes the recipe's ingredients for one pastry. Plus is disabled when the
  pantry left after the plan cannot cover one more; minus at 1 empties the slot; a recipe can be in only one slot (planning
  it again raises its count). Slots keep their places. Rules: node-free `BakePlanner` (`features/bakery/logic/`); the
  snapshot handed to Pastry Time is `ShiftPlan` (filled `PlanSlot`s).
- FR-2 The plan screen (the Recipes section of the spell book): left page, the known recipes from the cheapest to the
  dearest by selling price (computed from the recipes, equal prices in book order), each row the pastry icon,
  its name, each ingredient icon with what one pastry takes ("xN", red when short), the price of one pastry in Obols
  and "can make N" (what the pantry left covers); greyed out when not even one more can be planned. Right page: the
  cauldron as a semi-transparent underlay with the slots on top (empty: "Drop a recipe here"; filled: icon, name, minus,
  count, plus, worth). Drag a recipe onto the page or a slot, or double click it (touch: tap). A filled slot dragged out
  of the plan empties. Under the book: a box-like pantry strip with every discovered ingredient icon and what the plan
  leaves of it, updating live. Hovering a recipe (touch: pressing it) lights its ingredients in the strip and marks the
  short ones red. The plan shows its total: pastries and what they are worth. Start baking opens Pastry Time; there is
  no "bake more?" confirm any more (without slots of time it would always ask).
- FR-3 Leftover ingredients still spoil into the compost after Pastry Time (owner decision 2026-12-24); the spoil note
  stays under Start baking.
- FR-4 Second Oven is on sale: one more recipe slot (`extra_plan_slots = 1`), no requirement, placeholder price. Stand
  Mixer stays off; its old "+1 per batch" is now `extra_pastries_per_slot`, a placeholder until it gets a new effect.
- FR-5 Pastry Time bridge: the plan's slots become the results lines (the slot's count plus the upgrade pastries per slot),
  each baked or jinxed as a whole.

## Non-Goals

- Balancing: recipe amounts (now per pastry, the old per-batch amounts kept as placeholders), prices, Second Oven's
  price; all set later by the economy simulation.
- How a slot is baked in Pastry Time (PRD `pastry-time-heat-and-stir`).

## Success Metrics

A first-time player plans a bake without reading a tooltip; the totals show what a plan earns before baking.

## Open Questions

None.
