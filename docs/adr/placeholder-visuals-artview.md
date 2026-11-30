---
type: Architecture Decision Record
title: Placeholder visuals through ArtView
description: All characters, enemies, icons and backgrounds render through ArtView (texture or labelled colour block); 1920x1080 canvas_items stretch, nearest filtering, Compatibility renderer.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T13:02:08Z
status: stable
lifecycle: accepted
deciders: []
---

# Placeholder visuals through ArtView

## Status

Accepted

## Context

The prototype starts with no art (SDD 11.3) but must be able to swap in PixelLab pixel art and later hand-drawn art without logic changes.

## Decision

- `ArtView` (`core/ui/art_view.gd`) is the single visual component: it draws a texture when set, otherwise a coloured block with a label. Every resource with visuals (card, enemy, ingredient, recipe, encounter) has an optional texture plus a placeholder colour.
- `CardView` and `DeckPicker` in `core/ui/` are the shared card components.
- Design resolution 1920x1080, stretch mode `canvas_items`, aspect `keep`; default texture filter nearest (pixel art); Compatibility renderer so web export works.

## Consequences

Replacing a placeholder is assigning a texture in the inspector. Hand-drawn art later may want linear filtering per node.
