---
type: Architecture Decision Record
title: Each decoration names the biomes it may stand in
description: Cosmetic props and walk-in finds tick their biomes (forest, caves, sunlit depths, boss room) instead of a level range; the owner's list of what stands where; two of a kind keep apart
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-31T00:16:38Z
status: stable
lifecycle: accepted
deciders: []
---

# Each decoration names the biomes it may stand in

## Status

Accepted (owner, Trello #176). Amends `cosmetic-props-dress-stitched-rooms-from-seeded-slots-after-the-plan-check` and
`walk-in-finds-stand-round-a-gathering-spot-and-are-left-out-where-they-do-not-fit`.

## Context

Decorations and finds had a range of map levels. Most stood nearly everywhere (bone piles, bowls, candles, soul flames), so
the biomes looked alike, and the boss room, level 7 like the end of the sunlit depths, could not differ from them.

## Decision

- **Biomes, ticked in the Inspector.** `CosmeticProp.biomes` and `FindData.biomes` are flags of `DungeonBiome.Kind` (forest,
  caves, sunlit depths, boss room) and replace `min_level` / `max_level`. None ticked is a mistake a test catches. The prologue is the forest.
- **The owner's list:**
  - Sunken forest: soul flames, iron lantern, grave post, dead trees and rocks, hollow fallen log; find: ruined church.
  - Caves: bone pile, candle stubs, mushrooms, small shrine, both gravestones, hanging bones, rope and pickaxe, bedroll and
    pack; finds: graveyard, small shrine.
  - Sunlit depths: offering bowl, toppled mossy idol, overgrown snail shell, broken sundial, white flowers; find: giant nest.
  - Boss room: bone pile, hanging bones, and the standing growths `BossGloom` places; no find. Its dead birds are
    gone from the game and their places left empty (2027-01-01, owner, Trello #188).
  - Clusters, tall grass, edge plants and stones belong to a `DungeonBiome` already.
- **The plan knows its biome.** `RoomPlanner` sets `RoomPlan.biome` from the map node, with the same list the room is drawn by
  (`data/dungeon/biomes/biome_library.tres`). It is worked out again on Continue, never saved.
- **As full as before.** The dead trees and rocks that were only placed by hand or by the boss are props now
  too, so the forest and the boss room do not have to repeat a few kinds.
- **No twins side by side.** Two of the same prop stand at least `CosmeticPropLibrary.repeat_distance` apart; a slot that
  has nothing else to take stays empty.
- **A find alone in its biome can stay rare.** Weights that add up to less than 1 leave the rest of the rooms without one: the
  church is the forest's only find and would otherwise stand in every forest room that tries.
- **Lit remains at the exits** are lanterns in the forest and candles in the caves. The sunlit depths and the boss room have none;
  open gates glow by themselves.

## Consequences

- A new biome needs a new `Kind` and its name in the two flag lists.
- Props per room hardly change (before / after, 24 maps): forest 17 / 17, caves 16 / 17, sunlit depths 11 / 10, boss room 11 / 9.
  Forest rooms have fewer finds (the church only).
- A run saved before this change loads; its room shows other decorations, and may show another find or none.
- Drawings that changed biome changed name (`caves_grave_*`), `claude_art.gd -- move` keeps whose they are.
