---
type: Architecture Decision Record
title: The dungeon has three natural biomes by depth and nothing in its structure looks built
description: The dungeon has three natural biomes in order of depth (sunken forest, caves, sunlit depths; the parasite eats the light in the boss room); nothing in the structure looks built, what people or spirits made is decoration or a walk-in find; walls are rows of flat pieces and columns are round.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-28T17:16:26Z
status: stable
lifecycle: accepted
deciders: []
---

# The dungeon has three natural biomes by depth and nothing in its structure looks built

## Status

Accepted and built for every room (Trello #138; how: [the dungeon look](the-dungeon-look-is-one-biome-resource-per-depth-drawn-as-flat-unlit-cut-outs.md)). There is no test room (its card, #151, is part of #138): the concept
art is the approval (owner, 2026-12-28).

## Context

Every dungeon room has one look today: a dark cave, textured wall boxes, square pillars, Japanese decorations. The owner
wants the direction of Cult of the Lamb (flat drawings, dense scenery) and a dungeon with separate zones that nobody built.

## Decision

- **Three biomes, strictly by depth:** sunken forest (map levels 1 to 3), caves (4 and 5), sunlit depths (6 and the boss,
  7). A campfire can be on level 5 or 6, so one can stand in the caves. The prologue room is the forest, darker. A biome is
  a look for a whole room; the room sections stay shared.
- **The background stays the 3D abyss:** nothing painted and no flat silhouettes. Caves keep it as it is; the forest shows
  more red glows with rocks dark against them (owner, 2026-12-30: it was almost all dark); the
  sunlit depths wrap it in pale bright fog, with faint birds gliding through and now and then the shadow of a
  huge creature (owner, 2026-12-30), the only biome with either. The fight mist
  takes the biome's fog colour.
- **The boss room is the sunlit depths taken over by the parasite:** pale fog on the lit side, the dark abyss closing in
  round the boss. When the boss is beaten the dark pulls back and the pale fog returns.
- **Nothing in the structure looks built:** floor, walls, columns, edges and gates are natural. What people or spirits
  made is decoration or a find. No Japanese shrine look.
- **Solids are flat drawings, not textured boxes:** low walls are rows of upright pieces, one every 0.5 m where a wall runs
  away from the camera; a giant column is a tall drawing with a second one behind it, and looks round.
- **The far floor edge gets a low wall row;** the left, right and far edges sink into drifting fog
  (amended 2026-12-29, owner), black in the forest and the caves, pale in the sunlit depths and the boss room, with a few
  plants, roots and stones sticking out of it onto the floor; only the near edge is open with hanging pieces, in the
  sunlit depths and the boss room under a thick band of ground (amended 2026-12-30, owner). Low walls turn
  see-through while exploring when they hide the witch, an enemy, a spot or a door.
- **In a fight every decoration fades out completely** (shadow and glow too, and the enemies not fighting), so the fight
  is readable; floor, edge, background, low walls, columns, gates, pentagram and flat growths stay.
- **The parasite spreads through the drawings:** every piece of `pieces.png` has a clean version and two infected ones (light
  and heavy), a red layer of the same size and footprint, mixed by seed with shares that are designer data.
  They rise from room to room with depth, halved in the forest and the caves (amended 2027-01-01, owner), and what the witch can use (whatever carries the star, all its parts,
  and every gate) is never infected, in no biome and not in the boss room (amended 2026-12-30, owner; before, everything had
  infected versions and open gates were mostly clean).
- **Walk-in finds:** one asset of several drawings with small collision boxes, placed before the room is checked. A find
  usually holds one of the room's own ingredient spots, never an extra one, and Obi says a line the first time
  (placeholder text for now).
- **The concept art in `concept_art/dungeon/` is the target** (approved by the owner on 2026-12-28): simple pieces of a few
  plain shapes, like the witch. The backgrounds of its sunlit and boss scenes are not. Pieces it does not show are drawn
  in the same style, one version for all biomes. The church bell is golden, the grave post's rag dull brown.
- The rules and the list per biome are in `.claude/rules/art.md`.

## Consequences

- Walls, columns, edges and gates are drawn three times, all but the gates with infected versions. The sunlit depths need their own
  light and fog: today's are made for darkness.
- The sunlit floor gets four new mossy tiles. The owner's 12 tiles stay: earth in the forest, dark grey and pale blue in
  the caves.
- Rejected: a test room first; a painted sky, a painted misty valley and flat background silhouettes; biomes by path (less sense of a descent); an early room of a later biome; walls of gravestones and stakes (they
  look built, so they are decoration).
