---
type: Architecture Decision Record
title: Card faces are drawn by one shader with foil by rarity
description: CardView draws its whole face (frame by rarity, cost gem, panels, procedural art, rarity foil, pointer glare, hexed frame) in one canvas_item shader tuned by CardFaceLook; the labels stay Controls on top so text never goes through the foil.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T15:52:07Z
status: stable
lifecycle: accepted
deciders: []
---

# Card faces are drawn by one shader with foil by rarity

## Status

Accepted. Amended by `dreams-cards-are-white-spell-pages-and-a-symbol-names-the-kind`.

## Context

Cards were placeholder boxes: a flat `StyleBoxFlat` border in the rarity colour, the body filled by `CardFill`, a beige
"art" block (no card has art yet) and, on hexed cards, a second shader on a `HexBorder` child. The owner asked for cards
that look better, after the holographic cards of the `holo-cards` prototype (itself after pokemon-cards-css): rainbow
foil, glitter and a glare that follow the pointer. Every card is a `CardView` Control (hand fan, rewards, shop, Grimoire,
inspector), the web build runs on GL Compatibility, and `CardView.SIZE` and the text sizes are fixed by the readability
ADR. In holo-cards the foil plays around the printed text, never over it.

## Decision

`CardView` draws its whole face in `_draw` as one rect through its own `ShaderMaterial` of
`core/ui/card_face.gdshader`: the metal frame of the card's rarity (Common bronze, Uncommon silver, Rare gold,
Legendary iridescent; a hexed card's frame flows purple and gold with `HexedLook`'s numbers, a selected card's frame
is the selection colour), the body in the card's `CardKindPalette` colours (two hard halves stay), the cost gem, the
name banner, the text panel and the art window. A card without art gets a procedural night scene seeded by its name
(sky toward the card's colour, stars, a moon, clouds) with an emblem from `CardKindPalette.role_of` (burst, shield,
moon, rings, sparkle, spores); a card with art shows its texture there. Over it goes the foil of the rarity: none on
Common, rainbow over the art on Uncommon, rainbow on frame and body on Rare, cosmos and rainbow over the whole card on
Legendary. The foil drifts slowly at rest and follows the pointer while hovered, with a glare under it.

The labels stay Controls drawn on top, so the text is never under the foil. `CardView` passes the labels' rects to the
shader whenever the layout moves. Every number is a field of `CardFaceLook` (`data/ui/card_face_look.tres`). The
`HexBorder` node and `hexed_border.gdshader` are gone. Positions come from `VERTEX` through a varying, not `UV`.

## Consequences

- Cards read by rarity and role at a glance, and real art drops into the same window later with no code change.
- One material per card that uses `TIME`, so every visible card redraws each frame. The cost is a cheap per-pixel
  shader (fbm only on Legendaries); keep an eye on it on phones in a long Grimoire.
- The flying card copies (`CardFlightLayer`) still use `CardFill`: they are too small to need the face.
- The Card Lab's web cards are a separate rendering and do not follow.
- `tools/cards/card_gallery_probe.gd`, a `tools/web_shots` probe, photographs a gallery of real cards to check the look.
