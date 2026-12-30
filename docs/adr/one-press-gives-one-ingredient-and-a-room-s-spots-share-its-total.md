---
type: Architecture Decision Record
title: One press gives one ingredient and a room's spots share its total
description: A gathering spot can be used 1 to 3 times and each press gives exactly one ingredient; the uses of a room's about 6 spots add up to the room's total (10 to 14 by depth), one spot stands at the entrance, one by the feature, the rest off the way in dead ends and apart; depth makes ingredients rarer.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-30T18:02:36Z
status: stable
lifecycle: accepted
deciders: []
---

# One press gives one ingredient and a room's spots share its total

## Status

Accepted

Supersedes `gathering-spots-take-three-presses-each-giving-a-third`.

## Context

The owner (2026-12-29, Trello #156): "there are two gatherables at the beginning of the floor and then barely any, we need
more so exploration is rewarded". A stitched room kept both spots of its entry section, the feature's one, and none or one
more, shuffled over the room. Every spot took three presses and gave 3, 6 or 9 units, so depth gave more instead of rarer.
The owner then decided: about 6 spots a room, one at the entrance, each usable 1 to 3 times, one ingredient per press, the
uses adding up to a room total of about 10 early and about 14 deep. The bakery is balanced on it in a later change.

## Decision

- **One press, one ingredient.** A spot holds one ingredient kind and takes as many presses as it holds units
  (`GatherSpotState`). Reactions, the poof on the last press and the flush before a fight or a save are unchanged.
- **The room has a total, its spots share it.** `RoomStage.gather_total` (ingredients) and `gather_spots` (spots in all, the
  well not counted) are rows of `data/dungeon/generation_settings.tres`; `GenerationSettings.spot_uses` holds the 1 to 3.
  `GatherPlanner.split_uses` deals the total out at random from the room's seed.
- **Where they stand** (`GatherPlanner`, node-free, last step of `RoomGenerator`): one of the entry section's places, the
  feature's place, then the places worth most: off the way to the doors (in the final room: to the boss), in a dead-end
  chamber, far from the other spots and the well, plus a little chance. The worths are data in the same file.
- **Special rooms.** A miniboss room has no feature chamber: its sixth spot goes to one more of those places. A well still
  takes a place, picked first, but nothing from the total: the room keeps its spot count while there are places.
- **Too few places** never cost a room its seed. The spots left take more uses, up to 3. What still does not fit is
  `RoomPlan.gather_shortfall()`: a warning when the room is built, a column in `tools/rooms/gathering_report.gd`.
- **Depth gives rarer, not more.** The amount weights of `IngredientDepthRow` are gone; its rarity weights are unchanged.
- **The first room** still supplies the cheapest recipe with each kind rounded up to a multiple of 3 (today one barrel of 3
  flour, three presses). A kind that needs more is spread over several barrels of at most 3 while there are places; after
  that a barrel holds more, because the first room must never leave anything out. The prologue has no gathering spots.
- **Saves.** The room block keeps presses left per spot path. Runs saved before are dropped by the raised version of
  the section library (and the changed settings), not by `SAVE_VERSION`, which would have thrown the whole bakery away.

## Consequences

- Counted over 300 runs with every spot emptied (one way through the map, the first room's 3 flour not counted): a stitched
  room has 5.8 gathering spots instead of 3.5 and gives 12.4 ingredients instead of 17.3; a full run gives 74 instead of
  104. By rarity (common / uncommon / rare / legendary): 29 / 26 / 14 / 4.5 instead of 39 / 35 / 22 / 7. Recipes and prices are not
  retuned here.
- About 69% of the freely placed spots stand off the way to the doors; the rest are there because the layout has no other place.
- 3.6% of the rooms fall short, by 2.7 ingredients on average. More places in the sections would close that.
- The number of seeds a room takes is the same as before.
- A walk-in find stands round a gathering spot, so with more spots it nearly always fits (before: about half of the
  time). `FindLibrary.chance` goes from 0.75 to 0.4, so that finds stay about as rare as they were.
- Fights are staged as before or better (fight fit report, six maps).
- The Lucky Basket star (off the chart) still adds its bonus per press: with one unit per press it would double a spot.
