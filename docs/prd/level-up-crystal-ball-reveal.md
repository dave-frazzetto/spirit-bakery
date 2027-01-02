---
type: Product Requirements Document
title: Level-up crystal ball reveal
description: 'Every Obi level-up offer is revealed through a crystal ball ritual: three card backs flip one by one in ascending rarity with effects that grow with rarity, then the player picks on the same cards.'
tags: []
decisions:
  - the-crystal-ball-is-drawn-by-a-shader-in-whole-pixels-at-every-size
  - level-up-offer-revealed-on-the-picker-s-own-cards
  - obi-levels-trigger-card-offers
generated:
  by: arkouda/0.8.0
  at: 2026-12-17T12:56:16Z
status: stable
lifecycle: shipped
owner: []
---

# Level-up crystal ball reveal

## Status

Shipped (grilled with the owner 2026-12-17, from Trello card 49). Built in four slices: 1 cards and flips, 2 ball, fog and
skip, 3 rarity effects, 4 audio, debug tools.

## Problem

Level-ups are the main reward moment of a run and felt like a menu opening; rarity was only a border colour.

## Requirements

- FR-1 Order: bones land, the reveal screen covers the dungeon at once (no pop-up on the EXP bar), the ball ritual plays, three identical
  card backs appear, the cards flip one at a time left to right in ascending rarity, then the player picks on those cards.
- FR-2 The offer is sorted once (`LevelRevealPlan.sorted`): common, uncommon, rare, Legendary last; stable within a rarity.
- FR-3 The player picks inside the ball: the cards stay where they landed, glows included; Skip and Reroll fade in below.
  Cards can be picked about 0.4 s after the last flip. On a pick the others fade out, then the taken one leaves.
- FR-4 Ritual: dark background, a foggy crystal ball with a sharp glass edge on a dark pink cushion with a gold cord, "LEVEL UP!" written inside it, a zoom until it fills the screen, the words and the fog clear on the backs.
  2 seconds in all (the first version took 7; shortened by the owner).
- FR-5 The first ritual of a save cannot be skipped (flag `level_reveal_seen`, set when its flips finish). Later, three taps
  or clicks anywhere skip the ritual to the backs. Flips are never skipped and nothing explains the skip.
- FR-6 Several levels at once: one ritual, then one full card reveal per level; the screen closes after the last.
- FR-7 Flip effects: common a plain flip with a small puff; uncommon a short shake, a burst and a soft blue glow; rare a
  growing shake, a flight around the viewer, an explosion at the landing and a pulsing golden-purple glow. Each has its
  own sound. Cards of the same rarity each play their effect in full.
- FR-8 Keen Eye reroll: new backs and three quick plain flips, the same for every rarity; no ritual, no lasting glow.
- FR-9 An offer restored from a save lies face up at once; further pending levels get their backs and flips, no ritual.
- FR-10 Ambient loop on a Music bus, effects on SFX. The pause menu freezes picture and sound; abandoning the run takes the
  screen down at once.
- FR-11 Debug menu: "Reset level reveal", "Force rarities" (per slot, for the next offers until cleared). "End game at the
  bakery" counts the reveal as seen.
- FR-12 One or two cards are centred; an empty offer is skipped with no ritual.
- FR-13 The picture is pixel art that moves and grows by whole drawn pixels (Trello #200). The sounds are placeholders that can be replaced by file; all numbers are in
  `data/dungeon/level_reveal_settings.tres`.

## Non-Goals

Final art and sound, rarity odds, offer sizes, reveals for the shop or other offers, haptics, dungeon music and its
ducking.

## Success Metrics

Every level-up plays the reveal and ends in a working pick, skip or reroll; the owner can tell the three rarities apart by
the flip alone.
