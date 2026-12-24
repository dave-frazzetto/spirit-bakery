---
type: Product Requirements Document
title: Spell book planning
description: The night shift planning panel becomes an open grimoire (recipes as spells on the left page, tonight's incantation with rune slots and a Brew button on the right) and the kitchen's working table becomes a bubbling cauldron; rules unchanged.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-08T18:42:31Z
status: stable
lifecycle: approved
owner: []
decisions:
  - bakery-book-overlay-with-sections-and-a-stage
---

# Spell book planning

## Status

Approved

> 2026-12-24: the plan's night time slots, batches, yields, rune ring and "bake more?" confirm are replaced by recipe
> slots with pastry counts (PRD `bake-plan-slots`, ADR `the-bake-plan-is-recipe-slots-with-counts`).

## Problem

The night shift planning panel and the kitchen's working table look like generic UI and furniture. The bakery is run
by a witch: choosing what to bake should feel like reading a book of spells over a cauldron. Agreed with the owner on
2026-12-08.

## Approach

A presentation-only restyle. The kitchen's table spot becomes a cauldron, and the planning panel becomes an open
grimoire spread. `ShiftPlanner`, slots, reservations, order hints and Pastry Time are unchanged.

## Requirements

- FR-1 The kitchen's working-table spot becomes a bubbling cauldron (placeholder art: a pot, a glow, rising bubbles
  animated in code or a shader), labelled "Cauldron". Clicking or tapping it opens the spell book. When today's baking is
  done, it is cold (no glow, no bubbles) with the note "The cauldron is cold until tomorrow". Kitchen hints and texts
  that say "table" say "cauldron".
- FR-2 The planning panel is an open grimoire: two parchment pages with a spine, page edges and a leather cover
  border, with a serif or handwritten-style placeholder font and ink colours.
- FR-3 The left page lists the recipes as spells. Each entry has a placeholder illustration (the recipe colour or
  icon), the name as a spell title, the ingredients in ink with have and need, the slot cost on a mini night clock (candles were tried and dropped), the
  "ordered: N" hint as a bookmark ribbon, and the existing add interaction (click, drag, touch). If the recipes do not
  fit on one page, page-turn tabs or arrows browse them.
- FR-4 The right page is "Tonight's incantation": the night's slots drawn as runes (lit when used), the planned
  batches with remove, the reserved ingredients, "fills X of Y orders", and a "Brew" button in place of the old
  confirm, which keeps the existing confirm popup flow.
- FR-5 Every existing behaviour of the planning panel keeps working: block reasons (slots, ingredients), the read-only
  locked state, the "bake more?" popup, Obi's planning tour (its anchors still point at the right controls), and touch
  mode (tap to add, long press tooltips).
- FR-6 All new colours, fonts and sizes are exported properties or a Theme resource, so a designer can tune them.

### Book overlay with sections (2026-12-09, ADR `bakery-book-overlay-with-sections-and-a-stage`)

FR-2 to FR-4 are reshaped: the two-page spread becomes one book page beside a stage.

- FR-7 The cauldron, hot or cold, opens one full-screen dimmed overlay: on the left (~45%) a single tall grimoire page,
  on the right (~55%) a stage drawn in the world, not on paper (a dark warm kitchen, or a night sky for familiars).
  "Close the book" and Esc close it (Esc first closes the "bake more?" popup, and skips Obi's tour while it runs).
- FR-8 Three bookmark ribbons stick out of the book: Recipes, Upgrades, Familiars; each jumps to its section. The
  previous / next arrows page through the whole book across sections (recipe pages, upgrade pages, the familiars
  page). Every move plays the page-turn animation. The book always opens on the first recipe page. The page label reads
  e.g. "Recipes 1/2".
- FR-9 Recipes: the page shows the recipe rows as in FR-3. The stage shows the cauldron large in the middle inside the
  ring of night-slot runes (the count "Night slots used/total" under it) and, under it, tonight's incantation (the
  planned batches, removed with X or by dragging them out), the reserved ingredients, "fills X of Y orders", Brew with
  its confirm popup and the spoil note. A recipe can be dropped on the plan box or on the cauldron. Cold cauldron: the
  page is read only as before, the stage's cauldron is cold, Brew is disabled and Obi's note shows.
- FR-10 Upgrades: the page shows the Obols at hand and every upgrade that can still be bought (requirements owned, not
  yet owned), each with icon, name, description, Obol cost and Buy (disabled with the reason as tooltip, a long press in
  touch mode, when the Obols are short or a requirement is missing), paged when they do not fit. The stage lists the
  owned upgrades with what they do (a placeholder line when none is owned). This replaces the renovation ledger
  (PRD `bakery-day-loop` FR-13).
- FR-11 Familiars: the page shows a 2x2 grid of round medallions from the familiar roster (Obi with a placeholder
  portrait, three dark "?" medallions); clicking selects one (gold ring), Obi is selected on arriving. Under the grid:
  Obi's flavour line and "Stars lit: N/M" (the real count since PRD `familiar-constellations`), or "Unknown familiar". The stage shows Obi's star chart under a
  night sky (the placeholder chart until PRD `familiar-constellations` FR-10 made it the real, clickable chart) or, for a "?", a display-only summoning altar ("This circle has not
  answered yet..."). No summoning, no story beats.

## Non-Goals

- Changing any planning rule, slot count, recipe or the Pastry Time flow.
- Final art: every visual is a placeholder.
- Animations beyond the cauldron bubbles and a simple page-turn.
- The familiars' real star chart and its rules (now PRD `familiar-constellations`); summoning.

## Success Metrics

- Screenshots show the cauldron (hot and cold) and the grimoire (empty, partly planned, full, locked, touch).
- Screenshots show each section of the book overlay (recipes hot and cold, upgrades before and after a purchase, Obi and
  an unknown familiar).
- The existing bakery, night shift and full-loop tests pass unchanged, or with only node-path updates.
