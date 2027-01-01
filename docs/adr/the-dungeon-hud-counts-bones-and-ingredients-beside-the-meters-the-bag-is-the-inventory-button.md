---
type: Architecture Decision Record
title: The dungeon HUD counts bones and ingredients beside the meters, the bag is the inventory button
description: A spendable bone counter ends the HUD's health row and a bag button (randoseru icon, total ingredient units, (I) hint) ends the EXP row; the bag replaces the Inventory text button and the touch Bag button; bones still fly to the ankh.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T07:53:31Z
status: stable
lifecycle: accepted
deciders: []
---

# The dungeon HUD counts bones and ingredients beside the meters, the bag is the inventory button

## Status

Accepted. Amended by `one-pause-button-at-one-place-top-right`: there is no top bar any more, the counters stand bottom right and the
meters bottom left; the icons are drawings of the UI set and the "(I)" is only in the tooltip.

## Context

Trello card 81 asks for icons next to the dungeon HP bar: the bones in the inventory and the ingredients, the latter
shown as a Japanese school bag. ADR `abandon-run-lives-in-the-pause-menu-and-works-from-any-state` had taken the bone
count (with substance, gathered count and depth) out of the crowded top bar and left it in the inventory only. The top
bar is a fixed 108 px that holds exactly the two 40 px meter rows, and it had an "Inventory" text button beside Deck,
plus a separate large "Bag" corner button in touch mode.

## Decision

- The bone counter (a code-drawn `BoneIcon`, tilted to fit a square slot, and a number) ends the health row of the
  top bar. It shows the run's SPENDABLE bones (`RunState.bones`, the inventory's "Bones: N", lowered by the bone
  shop), held back while a `BoneBurst` flies and counted as each bone lands, through the same
  `hold_bones` / `land_bones` as the EXP bar. Bones keep flying to the ankh (`get_bones_target` unchanged). Passive,
  with a "Bones" tooltip.
- The bag button ends the EXP row: a code-drawn randoseru (`HudIcon.Shape.BAG`: boxy red leather, flap, clasp,
  straps; colours are exports), the total units of every ingredient owned (`GameState.total_ingredient_count()`,
  pantry stock carried in plus this run's drops, substance included; refreshed on `EventBus.ingredients_changed`) and
  an "(I)" key hint. It emits `inventory_requested` and REPLACES the "Inventory" text button; Deck stays.
- Touch mode: the "(I)" hides, the separate corner Bag button is removed, and the bag's tap area grows to
  `TouchSettings.hud_tap_min_size` around it (`HudBagButton._has_point`) while the bar keeps its height.
- Both counters bump when their number changes (checked once per frame, so a hold followed by the matching update
  shows no change). `DungeonHud.get_bag_target()`, `hold_ingredients(n)` / `land_ingredients(n)` let a later change
  fly gathered ingredients into the bag with the count waiting for them; nothing holds yet.
- Both live inside the top bar, so they hide with it in the prologue. Icons, not names: no word labels.
- This supersedes the line of ADR `abandon-run-lives-in-the-pause-menu-and-works-from-any-state` that removed
  bones from the bar and kept an Inventory text button; the rest of it stands.

## Consequences

- The bar shows the run's currency and the bag's fill at a glance; the inventory still lists the details.
- One on-screen way into the inventory on every platform (the bag), plus the `I` key.
- Placeholder art is drawn in code; real icons later replace the drawing with a TextureRect.
