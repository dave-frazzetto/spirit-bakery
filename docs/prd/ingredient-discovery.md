---
type: Product Requirements Document
title: Ingredient discovery
description: First-time ingredient reveal in the dungeon and a recipe book that fills from what the player finds
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T16:46:52Z
status: stable
lifecycle: shipped
owner: []
resource: https://trello.com/c/x4OIGYc5
decisions:
  - recipes-unlock-from-discovered-ingredients-tracked-per-save
  - a-recipe-appears-once-the-pantry-covers-one-pastry-and-recipes-take-one-ingredient-besides-substance
  - one-onboarding-per-day-for-spell-book-tabs-unlocked-by-calendar-day
  - the-spell-book-lists-recipes-by-selling-price-sorted-in-the-view
---

# Ingredient discovery

## Status

Shipped

## Problem

Every recipe was visible from the first minute and finding an ingredient felt like nothing: the bakery did not
reward exploring. The Trello card "Balance amounts and prices of pastries" (sections 3 and 6) asks for a recipe book
that fills from what the player finds and a moment of discovery the first time an ingredient is found.

## Requirements

> Amended 2027-01-02 (PRD `ingredients-from-monsters`): no recipe takes Substance, and one unit of an ingredient makes its recipe appear
> (FR-3). A new game's first finds no longer include Substance.

- FR-1 The save stores a discovered flag per ingredient. The first unit of an ingredient added to the pantry
  discovers it; spending it never undiscovers it. A new game discovers nothing.
- FR-2 The first time an ingredient is found in the dungeon the game pauses briefly with an overlay: "New ingredient
  discovered", the icon large in the centre as a black silhouette, then a short reveal (ring, sparkles) and its name
  under it. Only the ingredient, no recipe hint. Several found at once play one after the other. It waits until the
  witch is exploring (after a fight's lines, bones and offers) and the gathered icons have landed. A press or a key
  ends the hold early; the hold waits while the game menu pauses the game. First time only. A save while reveals are
  still owed (queued or on screen) keeps them: Continue plays them again.
- FR-3 A recipe shows in the spell book only once the pantry covers one pastry of it (Substance included); once it has
  appeared it stays for good. A new game opens an empty book with a note that a recipe appears once enough
  ingredients for a pastry come home; Obi's "no ingredients" line still
  plays when the pantry is empty, and also when no recipe is known yet. The cauldron glow after the first defeat,
  or after a first abandoned run, waits for a known recipe.
- FR-4 Newly known recipes appear one at a time (after the first three the rest together) on the next opening of the book, each on its page, with the spell
  book tab reveal's unfurl and sparkles, then glow with a "New" mark until looked at (pointer over it, a touch, a drag
  or adding it to the plan). A recipe that belongs between others in the price order first gets room: the rows below its
  place slide apart, then it unfurls in the gap. On a full page (4 rows) the bottom row fades out and is at the top of
  the next page. Closing the book on the way ends it cleanly: the recipe cut short is on its page at the next opening,
  marked "New", and the ones not yet played appear then, once each.
- FR-5 Obi's recipe tour and the spell book tab reveals start only after the recipes have appeared, and the tour still
  needs a recipe that can be planned (so with an empty book it waits for the first known recipe).
- FR-6 Old saves load with everything discovered and every recipe already seen. Debug end game and Jump to day (day 2
  and later) discover everything quietly, and so does the debug Fill pantry.

## Non-Goals

- Recipe hints, a list of undiscovered ingredients or silhouettes of locked recipes.
- The plan screen rework (3 recipe slots, pantry strip) and the economy balance of the same card: separate slices.
- Replaying a reveal lost to a run that ended in the same fight.

## Success Metrics

- A new game's first expedition reveals Ghostwheat and Substance, and the first opening of the book afterwards makes
  Plain Bun appear, then Obi's recipe tour plays.
- No old save loses a recipe or replays an appearance.

## Open Questions

- Should the reveal also play in the bakery for ingredients found there (garden)? Today the garden only returns
  compost, already discovered.
