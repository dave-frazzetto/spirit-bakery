---
type: Architecture Decision Record
title: In a fight health and mana are two balls and the piles are cards
description: Health is a red ball bottom left and mana a blue one bottom right, drawn from UI set pieces without a viewport; block is a shield on the health ball, the piles are small cards, End Turn is see-through while mana is left, and the sequence column explains itself in one icon's tooltip
tags: []
generated:
  by: arkouda/0.8.0
  at: 2027-01-02T02:32:48Z
status: stable
lifecycle: accepted
deciders: []
---

# In a fight health and mana are two balls and the piles are cards

## Status

Accepted

## Context

The fight screen was the last one with flat boxes and long texts: a health bar under the witch, a mana panel with orbs, two
text buttons for the piles and a sequence column with a title and explaining lines. The owner approved a drafted layout in the
pixel-art UI set (ADR `the-ui-is-one-pixel-art-set-baked-into-the-project-theme`).

## Decision

- **Two balls.** `HealthBall` bottom left, `ManaPool` bottom right, both a `LiquidBall`: rim in the familiar's colours, red or
  blue liquid that falls with the value, the number inside. Block is a small shield with its number on the health ball. The
  witch has no bar or block badge in a fight; her statuses stay under her. Damage, heal, block and their previews show at the ball.
- **Mana parts.** The mana ball is parted in one part per mana. With more than a turn gives it has more parts and a golden number.
- **Drawn cheaply.** The ball is a `_draw` of a few pieces out of the one atlas: no `SubViewport`, no shader, no `_process`. It
  draws again only when its level moves by a drawn pixel.
- **Piles** are `FightPile` buttons: card backs in the familiar's colours, and one plain card in the colour of the familiar's
  cards (`FamiliarColours.card_ramp`). Their names are in the tooltips.
- **End Turn** is a brown square above the discard card, see-through while mana is left and always pressable.
- **The sequence column has no text.** One icon (1, 2, ...) on top holds the explanation and what fits next in its tooltip, on
  touch also what the selected card would do. While a card is hovered or held over the column its frame takes the colour of the
  verdict, and the tag over the card carries the word, with a second line for missing Moonlight or a won fight: with a mouse the
  pointer is on the card, so the icon cannot be read then.
- Turn, Speed, pause and End Turn are brown; the column, the meters, the rims and the piles wear the familiar's colours.

## Consequences

- A new familiar needs only its `.tres` of colours; the balls and piles follow with the bake.
- Players must hover or long press the icon to read how the sequence works; the first-fight story lines still teach it.
- The loose drawings of the fight are theme icons (`UiSetBaker.FIGHT_ICONS`), a second sort of piece next to the style boxes.
- Fewer draw calls in a fight with four enemies than before (numbers in `docs/performance/README.md`).
