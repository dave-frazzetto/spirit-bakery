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
decisions: []
---

# Spell book planning

## Status

Approved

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

## Non-Goals

- Changing any planning rule, slot count, recipe or the Pastry Time flow.
- Final art: every visual is a placeholder.
- Animations beyond the cauldron bubbles and a simple page-turn.

## Success Metrics

- Screenshots show the cauldron (hot and cold) and the grimoire (empty, partly planned, full, locked, touch).
- The existing bakery, night shift and full-loop tests pass unchanged, or with only node-path updates.
