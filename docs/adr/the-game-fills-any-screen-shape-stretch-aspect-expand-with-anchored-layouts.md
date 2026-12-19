---
type: Architecture Decision Record
title: 'The game fills any screen shape: stretch aspect expand with anchored layouts'
description: The view expands past 16:9 instead of drawing black bars (window/stretch/aspect expand); screens are anchored to edges or centre, never placed for exactly 1920x1080.
tags: [ui, web, mobile, rendering]
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T22:10:15Z
status: stable
lifecycle: accepted
deciders: [owner]
---

# The game fills any screen shape: stretch aspect expand with anchored layouts

## Status

Accepted

## Context

The project set the `canvas_items` stretch mode but no aspect, so Godot used `keep`: exactly 16:9, with black bars on
every other shape. Phones in landscape are about 20:9, and a desktop browser tab is wider than 16:9 because tabs and the
address bar take height, so most web players saw bars. Tablets got them at the top and bottom.

## Decision

`window/stretch/aspect` is `expand`. 1920x1080 is the minimum view: a wider screen adds width, a taller one adds height,
and text and cards keep their size relative to the shorter fit.

- A `Control` is anchored to the edge or centre it belongs to. HUD pieces go to their corner, hand-placed pictures to the
  centre, floors and skies stretch. No script or scene assumes the view is 1920x1080; code reads `get_visible_rect()`.
- `GameMenu.corner_position_by_scene` stays in 1920x1080 pixels; a position in the right half keeps its distance to the
  right edge.
- The tests run at 1920x1080 through GUT's pre-run hook (`tests/support/gut_pre_run.gd`): the headless window is 64x64,
  which `expand` would turn into a square view.

## Consequences

- A new screen is checked with `tools/web_shots/run.mjs` at 1920x1080, 2400x1080 (phone) and 1440x1080 (tablet).
- Wider screens see more of a room, including the dark outside a wall when the witch stands near it.

## Alternatives considered

- `keep` (before): no layout work, but black bars for most web players.
- `keep_height` / `keep_width`: fills one direction only, so tablets or phones would lose part of the view.
