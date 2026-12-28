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

Accepted. A decision about the look: nothing of it is built yet. The test room (Trello #151) tries it, wave 3 (Trello #138)
brings it to every room.

## Context

Every dungeon room has one look today: a dark cave, textured wall boxes, square pillars, Japanese decorations. The owner
wants the direction of Cult of the Lamb (flat drawings, dense scenery) and a dungeon with separate zones that nobody built.

## Decision

- **Three biomes, strictly by depth:** sunken forest (map levels 1 to 3), caves (4 and 5), sunlit depths (6 and 7: the
  campfire before the boss, then the boss). A biome is a look for a whole room; the room sections stay shared.
- **The boss room is the sunlit depths taken over by the parasite.** The light comes back when the boss is beaten.
- **Nothing in the structure looks built:** floor, walls, columns, edges and gates are natural. What people or spirits
  made is decoration or a find. No Japanese shrine look.
- **Solids are flat drawings, not textured boxes:** low walls are rows of upright pieces, one every 0.5 m where a wall runs
  away from the camera; a giant column is a tall drawing with a second one behind it, and looks round.
- **Walk-in finds:** one asset of several drawings with small collision boxes, placed before the room is checked. A find
  usually holds one of the room's own ingredient spots, never an extra one, and Obi says a line the first time
  (placeholder text for now).
- **The concept art in `concept_art/dungeon/` is the target** (approved by the owner on 2026-12-28): simple pieces of a few
  plain shapes, like the witch.
- The rules and the list per biome are in `.claude/rules/art.md`.

## Consequences

- Walls, columns, edges, gates and backgrounds are drawn three times. The sunlit depths need their own light, fog and
  background: today's are made for darkness.
- The sunlit floor gets four new mossy tiles. The owner's 12 tiles stay: earth in the forest, dark grey and pale blue in
  the caves.
- Once the test room is approved, an ADR about how it is built replaces
  [the inner walls and giant pillars](inner-walls-are-flat-drawn-pieces-and-big-blocks-are-giant-pillars-that-turn-see-through.md).
  Until then that one describes the game.
- Rejected: biomes by path (less sense of a descent); an early room of a later biome; walls of gravestones and stakes (they
  look built, so they are decoration).
