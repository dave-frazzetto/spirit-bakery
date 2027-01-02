---
type: Architecture Decision Record
title: Bakery book overlay with sections and a stage
description: 'The cauldron opens one spell book overlay: a single paged grimoire page (Recipes, Upgrades, Familiars, jumped to by bookmark ribbons) beside a stage drawn in the world; it replaces the two-page planning spread and the renovation ledger spot.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-09T10:47:32Z
status: stable
lifecycle: accepted
deciders: []
---

# Bakery book overlay with sections and a stage

## Status

Accepted

## Context

The bakery had two separate screens for the witch's book work: the spell book planning panel (a two-page grimoire
spread, PRD `spell-book-planning`) opened from the cauldron, and the renovation ledger, a second kitchen spot that
opened a generic Upgrades panel of cards (PRD `bakery-day-loop` FR-13). Familiars (Obi's star chart and the other
spirits bound to the bakery) need a home next. Three screens, three spots and three visual languages do not scale, and
the ledger looked like generic UI. Agreed with the owner on 2026-12-09: one book, several sections.

## Decision

- The cauldron (kitchen spot `TableButton`, hot or cold) opens ONE full-screen overlay, the spell book. The ledger spot,
  `UpgradesPanel` and `UpgradeCard` are removed. The overlay keeps the class `PlanningPanel` (scene
  `features/bakery/planning_panel.tscn`, unique name `%PlanningPanel` in `bakery.tscn`) so its planning API, the
  onboarding tour areas and the tests stay unchanged.
- Layout: the left ~45% is a single tall grimoire page (parchment, the grimoire theme); the right ~55% is a STAGE drawn
  in the world, not on paper (`StageBackdrop`: a warm hearth-lit kitchen, or a night sky for familiars; since 2027-01-02 a paper page instead of the
  kitchen, in the pixel-art UI set). Three bookmark
  ribbons sticking out of the book jump to a section; the previous / next arrows page through the whole book, crossing
  sections; every move plays the page-turn sheet; the book always opens on the first recipe page.
- Sections, each a page part and a stage part:
  - Recipes: the recipe rows as today on the page; on the stage the cauldron inside the ring of night-slot runes, with
    tonight's incantation, the orders hint and Brew under it. A recipe can be dropped on the plan box or the cauldron.
  - Upgrades (`UpgradesBook`, `UpgradesStage` in `features/bakery/book/`): what can still be bought on the page (paged),
    what is owned, with its effect, on the stage. Buying stays `UpgradeShop.buy`.
  - Familiars (`FamiliarsBook`, `FamiliarStage`): a medallion per `FamiliarData` of `data/familiars/familiar_roster.tres`
    (`FamiliarRoster`, in `core/data_types/`); the stage shows the selected familiar's star chart (a swappable scene,
    `FamiliarStage.chart_scene`, a placeholder for now) or a display-only summoning altar for an unknown one.
- Each section part is its own scene, reads `GameState` and listens to `EventBus` on its own; the overlay only shows
  and hides them and wires the familiar selection to the stage (call down, signal up). Drawn pieces are nodes with a
  script in the overlay scene or scenes instanced at runtime, never nodes added under an instanced scene's inner node
  (the web export dropped one).

## Consequences

- One spot, one overlay and one visual language for the witch's book; a new section is a page scene, a stage scene,
  a ribbon and an entry in the overlay's section list.
- The overlay script grows a small navigation model (section, page in section, global page); the planning logic is
  unchanged and still lives in `ShiftPlanner`.
- Familiars are data (`FamiliarData`) with no rules yet; the star chart arrives later by swapping the stage's chart scene.
- Upgrades are reached through the cauldron only, also when it is cold.
