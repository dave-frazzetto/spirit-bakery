---
type: Architecture Decision Record
title: Gathering spots take three presses each giving a third
description: Every gathering spot holds one ingredient kind in a multiple of 3 units and takes exactly three presses; each press plays the spot's reaction and grants a third, only the third press poofs it away; presses left are saved per spot.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T17:13:00Z
status: deprecated
lifecycle: superseded
superseded_by: one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total
deciders: []
---

# Gathering spots take three presses each giving a third

## Status

Superseded by `one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total`: a press gives one ingredient and a spot takes 1 to 3 presses.

## Context

The owner (2026-12-24): now that gathering has per-kind animations (ADR
`gather-reactions-per-spot-kind-grant-when-the-animation-ends-flush-on-every-exit`), ingredients should always come in
sets of multiples of 3 and every set needs its own press, each playing the animation; the gatherable disappears only on
the last press, to make collecting more gamified. Clarified: one ingredient kind per spot, always exactly 3 presses per
spot. Until now a spot rolled `rolls_per_spot` (2) ingredients by depth, one unit each, and gave them all in one press
(`presses = 1` on every section spot, ADR `dungeon-balance-targets-a-first-boss-win-around-day-6`); the edge room's
`RecipeSupplySpots` split the cheapest recipe into one-press spots of about two units, kinds mixed.

## Decision

- **Three presses, a third each.** `GatherSpotState.PRESSES = 3` for every spot; the per-spot `presses` export is gone.
  A spot's `yields` is everything it holds; press *i* gives `GatherSpotState.share(total, i)` (a third, any remainder on
  the later presses, so even an odd authored amount adds up). Each press plays the spot kind's reaction and its grant
  lands when the reaction ends (unchanged ADR); only the third press poofs the spot away. Unanimated paths (instant,
  headless, the prologue) grant each press at once.
- **One kind per spot, multiples of 3.** `IngredientDrops.roll_spot` rolls one ingredient (rarity by the depth row, then
  ingredient by `gather_weight`) and an amount of 3, 6 or 9 by the depth row's new amount weights
  (`IngredientDepthRow.amount_3 / amount_6 / amount_9`, placeholder numbers); `rolls_per_spot` and the per-rarity
  amounts are removed.
- **The edge room's supply**: `RecipeSupply.split` gives one spot per ingredient kind of the cheapest recipe (Substance
  still from the guard), its need rounded up to a multiple of 3 (`GatherSpotState.round_up_to_sets`); with fewer places
  than kinds the last spot also holds the rest, so a batch is always possible. The "at least two spots" rule is dropped:
  a one-kind recipe (Plain Bun: 2 flour) is one barrel of 3 flour, pressed three times.
- **Prompt and prop**: the interact prompt is the plain "E: gather": no ingredient icon, no +N, no pips counting the
  presses left (the spot vanishing on the third press and the ingredients flying into the bag say it all), and the prop carries no label. The touch interact button is unchanged ("gather").
- **Save**: the room block already stores presses left per spot path (`RunSave`); a half-gathered spot resumes with its
  presses left and gives only the remaining thirds. The shape did not change, so `SAVE_VERSION` is not bumped (a room
  saved before this resumes with each untouched spot's 1 press left read as one third left).
- Every pending grant is still flushed before a fight, a room change, the run's end and a save.

## Consequences

- A spot gives at least 3 units instead of 2: the dungeon's ingredient supply goes up until the balance pass retunes
  the depth rows' amount weights, how many spots a room keeps (`generation_settings.tres`) and the recipes.
- The Lucky Basket star code (off the chart) adds its bonus per grant, so three times per spot now.
- This amends ADR `dungeon-balance-targets-a-first-boss-win-around-day-6` (one press per spot) and ADR
  `ingredients-have-a-rarity-and-gathering-spots-roll-them-by-room-depth` (rolls per spot, units per roll by rarity).
- Tests: the node-free three-press rule, thirds, rounding, resume mid-spot, the drop roll's multiples of 3 and the
  supply split; the world's three presses and flush in `test_room_world`.
