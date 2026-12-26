---
type: Architecture Decision Record
title: The spell book lists recipes by selling price, sorted in the view
description: The spell book lists recipes cheapest first by selling price, computed from the data by `RecipeBook.recipes_by_price()` (ties keep the book order, the resource is never reordered); a new recipe waits until its neighbours have slid apart (`RowSlide`), and every appearance step can be cut short
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-26T17:57:26Z
status: stable
lifecycle: accepted
deciders: []
---

# The spell book lists recipes by selling price, sorted in the view

## Status

Accepted

## Context

The recipe pages of the spell book listed the recipes in the hand-kept order of `RecipeBook.recipes`. New recipes were
appended at its end and prices change often, so the order meant nothing to the player. The owner asked (Trello card 128)
for the order of the selling price, and for a newly discovered recipe that belongs between two others to be given room as
it appears. The rows sit in a `VBoxContainer`, and a container that lays out again resets the scale the unfurl animates.

Closing the book in the middle of an unfurl also left the coroutine that plays the appearances waiting for a signal that
never came: the panel said it was still revealing, and the next opening resumed the old run beside the new one, so each
recipe appeared twice.

## Decision

- `RecipeBook.recipes_by_price()` returns a sorted copy, ascending by `RecipeData.walk_in_price`; equal prices keep their
  order in the book (compared explicitly, `sort_custom` is not stable). The resource is never reordered: every other
  screen, the cafe's weighted pick and the economy sim read `recipes` as before. Only the spell book uses the price order.
- A recipe that belongs between others: the page is held as it was for a beat, on a full page the bottom row fades out
  (it is at the top of the next page from then on, no page turn follows it), the rows below the place slide down, and only
  then the recipe unfurls in the gap.
- The page is laid out in its final state at once and the rows are drawn from their old places with
  `Control.offset_transform_position` (`RowSlide`, times and easing exported). No spacer rows, no animated layout.
- `RecipeRow.presence` hides a row on top of its grey-out, so a plan change in the middle never brings it back.
- Steps that are awaited end with a signal that carries whether they completed (`RowSlide.step_ended`,
  `TabReveal.reveal_ended`), also when cut short. Each opening of the book has a run number: a run that resumes and finds
  another number stops.

## Consequences

- Changing a price in the Inspector moves the recipe in the book; nothing else has to be kept in order.
- A recipe that appears on a full page moves another one to the next page.
- Closing the book, or turning the page, in the middle of a slide puts every row in its place; a recipe cut short by
  closing is on its page at the next opening with its "New" mark, the ones after it stay due.
- `offset_transform_*` needs Godot 4.7.
