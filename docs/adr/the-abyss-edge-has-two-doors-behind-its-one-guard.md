---
type: Architecture Decision Record
title: The abyss edge has two doors behind its one guard, so the first route choice comes right after the start
description: The edge room gets a second exit door beside the first, both opened by the one Strange Creature fight; WorldEnemy.also_blocks lets a guard keep several doors closed, and the map's level 2 has two nodes (edge_doors = 2)
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T18:00:00Z
status: stable
lifecycle: accepted
deciders: []
---

# The abyss edge has two doors behind its one guard, so the first route choice comes right after the start

## Status

Accepted. Extends `dungeon-maps-are-generated-from-the-run-seed`: the edge is no longer followed by a single node.

## Context

The first room had one door and one guard, so level 2 of every map was one forced node and the first choice of route
came a level later. The player should choose from the start, after the one fight the edge always holds.

## Decision

- The edge room has two exit doors side by side in its back wall (slots 0 and 1), both behind the Strange Creature.
- A guard blocks its `door_slot` and any `also_blocks` slots: one fight, all those doors open when it falls
  (`WorldEnemy.also_blocks`, `RoomRules.add_enemy(..., also_blocks)`). The layout checker, the route sim and the playthrough
  helpers read the same list.
- `MapGenerationSettings.edge_doors` is 2, so level 2 has two nodes (the generator already took its width from `edge_doors`);
  the level-2 row of `stages` is removed, since the width of level 2 never came from it.
- Balance is checked with the route sim (day 1 mean share 45.7% against 47.3% before, day 6 boss wins 15% against 12%,
  day 7 27% against 25%), with no number changed.

## Consequences

- Saved runs from before are dropped once, because the map settings are part of the run fingerprint.
- The layout checker no longer counts a miniboss den's extra fight among the room's regular fights. It did before, and a
  level 4 or 5 miniboss room would have failed the 3..7 fight range the old fixed map never produced.
