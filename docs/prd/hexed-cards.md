---
type: Product Requirements Document
title: Hexed cards
description: 'The owner permanently hexes one copy of a deck card at the cauldron''s Hexes page for Obols: a stronger version of the same card with an iridescent border.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-15T19:45:31Z
status: stable
lifecycle: approved
owner: []
decisions:
  - hexed-cards-are-separate-card-files-linked-by-hexed-of
  - bakery-book-overlay-with-sections-and-a-stage
---

# Hexed cards

## Status

Approved

## Problem

Obols buy bakery upgrades and stars, but nothing lets the owner invest in the cards they actually play. The starter deck
never changes between runs except by what a run adds, so a favourite card stays as weak as on day one.

## Approach

At the cauldron's spell book a fourth bookmark, Hexes, lets the owner permanently hex ONE copy of a card of the
permanent deck (`GameState.deck`) for Obols. A hexed card is a stronger version of the same card, drawn with an
iridescent purple-and-gold border.

## Requirements

- FR-1: Hex number n costs `base + step * (n - 1)` Obols, n = hexed copies already in the deck + 1 (`data/bakery/hex_settings.tres`: 20 and 10). Permanent, no refund.
- FR-2: One copy at a time: the copy picked on the page is swapped in place for the card's hexed version.
- FR-3: A hexed version has +50% on every number rounded up (doubled where +50% is too small), the same name and usually the same cost (mana and chain cost; a hex may lower it: hexed Daydreaming costs 0). Pillow Punch 6 damage, Dreamcatcher 6 block, Moonlight Beam 2 damage and 2 Moonlight.
- FR-4: Each hexed card is its own file in `data/cards/hexed/` (`hexed`, `hexed_of` = base card id), written by the card importer. Only the cards of the starter deck have one: Pillow Punch, Dreamcatcher, Moonlight Beam, Daydreaming (owner's rule, 2027-01-01). Any other card cannot be hexed (the page says so), and a saved copy of a hexed card that no longer exists loads as its plain card.
- FR-5: Hexed cards are hidden like tokens from reward offers, the bone shop, the Grimoire list, the debug add-card list and the Combat Test's All cards deck.
- FR-6: `CardView` draws a hexed card with an animated purple-to-gold border and a light sweep every few seconds (the frame of `core/ui/card_face.gdshader`, ADR `card-faces-are-drawn-by-one-shader-with-foil-by-rarity`; colours and speeds in `data/ui/hexed_card_look.tres`), everywhere a card is drawn.
- FR-7: The Hexes page lists the deck's copies grouped by card (hexed last, shiny), the next price and the Obols. The stage shows the picked copy as it is and hexed side by side over the cauldron, the Hex button, a confirm popup ("Hex Pillow Punch for 30 Obols? This is permanent.") and a cauldron flare after it. Open while the cauldron is cold too.
- FR-8: A hexed copy saves as the hexed card's path (no new save fields); the hex autosaves.
- FR-9: Debug menu Cards tab: "Hex / unhex selected" flips a deck copy for free.

## Non-Goals

- Hexing cards during a run, un-hexing for a refund, or hexing several copies at once.
- A hexed version of any card outside the starter deck.
- Hexed cards as rewards or in shops.

## Success Metrics

- The owner can spend Obols on the Hexes page and the hexed copy shows its border in the next fight's hand.
- Changing a hexed version is one importer row; no code changes.

## Open Questions

- None.
