---
type: Architecture Decision Record
title: 'Readability: bigger text and cards on every platform, one base theme'
description: 'The 14-22 px text and the 180x250 card were too small on every platform: a project base Theme (default 24, buttons 28), no text under 22, CardView 252x350 (reward and shop cards drawn 1.15x), raised card zoom 1.25; a deliberate exception to ''desktop unchanged'' for text and card size only.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-14T10:27:18Z
status: stable
lifecycle: accepted
deciders: []
---

# Readability: bigger text and cards on every platform, one base theme

## Status

Accepted

## Context

Playtest feedback of 13/12/2026: text of 14-22 px (cards, panels, badges) and the 180x250 card were hard to read, on
desktop as well as on phones. The touch-mode ADR (`touch-mode-for-mobile-web`) keeps mouse and keyboard play unchanged,
which would have kept desktop small.

## Decision

- Readability applies on every platform: a deliberate exception to "desktop unchanged", for text and card size only.
- `gui/theme/custom` is `data/ui/base_theme.tres`: default font size 24, buttons (and check boxes, option buttons, tabs)
  28. Targets: body 24, buttons 28, headings 32, titles 40+; no hard-coded font size under 22 in `features/` and
  `core/` (tiny glyph badges and empty-label art placeholders excepted).
- `CardView.SIZE` is 252x350 (1.4x): rules 22, name 24, cost 36. Reward cards (`DeckPicker.card_scale`, the reward
  picker) and the bone shop stock are drawn at 1.15x (about 290x400) through `DeckPicker.wrap_scaled`. The hand still
  peeks at `hand_peek_fraction` 0.35; the raised hand card and the touch-selected card zoom 1.25
  (`hand_raised_scale`, `TouchSettings.selected_card_scale`); the inspector scale drops to 1.8 so the long-press card
  keeps its on-screen size.
- Panels that held cards were enlarged or re-laid (bone shop, cauldron, altar, deck overlay, mana pool).
- The touch tooltip bubble hides on a scene change, when the game menu or the debug overlay opens or closes, on any key
  press, and when the control that asked for it is hidden or freed; in touch mode Godot's native hover tooltips are off
  (a huge `gui/timers/tooltip_delay_sec`) so the long-press bubble is the only tooltip. `KeywordTooltip` hides on
  the same menu and scene events.

## Consequences

- Everything reads at 1080p on desktop and on phones; denser screens (bone shop, guest bubbles with two items) are
  tighter and were re-laid by hand.
- A new Label is 24 px without an override; a new font size under 22 should be a conscious exception.
- Card art and any future card-sized layout must use `CardView.SIZE`, never literals.
