---
type: Architecture Decision Record
title: Dreams cards are white spell pages and a symbol names the kind
description: Every Dreams card is a white page with Obi's blues in pixel art (CardPageLook, card_page.gdshader); a symbol under the mana gem names its kind by shape (CardKindSymbols), the border's metal and 0 to 3 studs its rarity; nothing in combat is told by colour alone; the art window never changes size, long texts get smaller; Oni cards and the Spore keep the older face for now
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-30T20:31:23Z
status: stable
lifecycle: accepted
deciders: []
---

# Dreams cards are white spell pages and a symbol names the kind

## Status

Accepted. Amends `card-colours-show-utility-halves-and-linkers-are-their-own-pink-kind` (its roles stay the rule, their
colours leave the Dreams cards), `card-faces-are-drawn-by-one-shader-with-foil-by-rarity` (now the older face, for cards
of a school without a page) and `red-marks-the-parasite-and-danger-green-is-the-brew-purple-and-white-are-the-witch-s`
(red no longer marks attack cards; the parasite's red and the brew's green stay).
Amended 2027-01-01 (Trello #196): the ribbon wears the kind's colour.

## Context

A card told its kind only by its body colour, and its rarity mostly by the frame's tint: no use to a player who does not
tell those colours apart. The owner (Trello #117, 2026-12-30) wants accessibility: one symbol per kind, one per double
kind, right under the mana on a ribbon at the top left, and every card of the Dreams school white with the blues of Obi.

## Decision

- **Nothing in combat is told by colour alone.** A shape, a number, a word or a weight says it too. A colour may
  repeat what the symbol says, never say it alone.
- **Eight symbols** (`CardKindSymbols`, `data/ui/card_kind_symbols.tres`), white, see-through where
  a double kind is cut out, by `CardKindPalette.role_of`: Attack sword, Defense shield, Utility five-pointed star, Spender crescent, Linker two chain
  links, Attack + Defense shield with a sword cut in, Attack + Utility sword and star, Defense + Utility shield with a
  star cut in. The Spore has none.
- **The ribbon wears the kind's colour** (owner's choice, `CardPageLook.ribbon_colors_of`) under the white symbol: Attack
  Bakery warm shadow, Defense Obi blue shadow, Utility Witch purple shadow, Spender Moonlight yellow dark, Linker Link pink
  shadow. A double kind splits the ribbon in the middle, in the order its symbol shows. Never Parasite red: that is the
  parasite. `ribbon.png` is the ribbon's inside in white; the shader lays the colours over it. The strips of the sequence
  column, the cards in flight and the plate of `CardKindLine` wear the same colours.
- **The face belongs to the school.** `CardFaceLook.pages` maps a school to a `CardPageLook`; `CardView` then draws the
  page with `card_page.gdshader` and its own labels (`Page` in the scene). A school without one keeps the older face:
  today Oni and the Spore, restyled in a later slice.
- **The page** is pixel art of 126x175 at two screen pixels per pixel: white paper, ribbon with gem and symbol, name in
  ink, art window, runes, blue parchment for the rules. The gem looks the same on every card.
  Since the owner's feedback of 2026-12-31 (Trello #191) it is a dark blue orb with a gold rim, 29x29, wider than the ribbon, with a
  bigger digit centred by its visible shape, not by its line; the art window is 94x66 (was 104x73), 5 pixels above the parchment.
- **Rarity** is the border's metal and 0, 1, 2 or 3 studs at the bottom. The smooth foil is gone: a Rare has one pixel
  glint now and then, a Legendary three and a slow shimmer; a hexed border flows purple and gold in hard steps.
- **The art window never changes size.** A card without art shows the placeholder of its kind
  (`CardPageLook.placeholders`, `data/ui/dreams_card_placeholders.tres`), its symbol drawn large. A normal card with a long
  text says it shorter at the same size (`CardShortWording`, `data/ui/dreams_short_wording.tres`); a cauldron card gets smaller
  letters first, never below 20 px (`CardPageLook.smallest_rules`), then the short wording. Its tooltip shows the full text; long names get smaller, then take two lines.
- **A Moonlight clause** that can be paid is bold yellow with a filled moon, one that cannot is plain and pale with an
  outline moon.

- **Every other place follows.** An entry of the sequence column is a strip of the page: ribbon with cost and symbol, name in
  ink, rules on blue. The crescent of a spender there tells its gate: white, then filled yellow when paid or a pale outline when
  not (any card with a gate shows the crescent once it has resolved). A flying card is a small white and blue page. The
  tooltip, the touch inspector and the Grimoire name the kind beside its symbol (`CardKindLine`); the Grimoire filters by
  these kinds and the cauldron speaks of kinds, never colours. Enemy entries stay dark red, marked "E".

## Consequences

- The cauldron and the importer still use `role_of`; only the look moved.
- A new school gets its look from a `CardPageLook` file, without code.
- The utility star has five fat points and lives only on cards; the thin four-pointed star still means "you can use this".
- The shader redraws its pixels evenly at every card scale and uses mipmaps when a card is shown small, so the page's
  drawings are imported with mipmaps.
- Shorter wordings for the longest texts follow in their own change; until then some cauldron cards go below 20 pixels.
