---
type: Architecture Decision Record
title: The abyss look is one resource RoomWorld applies to every room at load
description: Light, fog, flagstone floors, masonry walls, the cave round the room, eyes, motes, vignette and the cap on prop lights live in AbyssLook (one file per biome's look); RoomWorld restyles each loaded layout's plain pieces and builds the cave in code, so sections stay untouched.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T10:42:18Z
status: stable
lifecycle: accepted
deciders: []
---

# The abyss look is one resource RoomWorld applies to every room at load

## Status

Accepted

## Context

The abyss looked like a placeholder garden: green grass floors (the `GroundPatch` default), flat lavender wall boxes,
white labelled cards for every cosmetic prop, flat lighting and a flat purple void past the walls. It should feel like
a proper dungeon over a cavern. Room interiors are stitched at run time from about 80 section scenes, plus the
hand-made edge and prologue rooms, and they all use the shared `core/world` pieces (`GroundPatch`, `WallBlock`) with
default tints. The bakery and the shop front use the same pieces with their own explicit tints and must keep their
look. The web build runs the Compatibility renderer: no volumetric fog, at most 8 lights per mesh, and draw calls
matter on phones.

## Decision

- One designer-tunable resource, `AbyssLook` (`data/dungeon/abyss_look.tres`, exported on `RoomWorld`), holds every
  number of the look: void, ambient and moonlight colours, depth fog, glow, floor tint and moss, wall colour, the cave,
  eyes, motes, vignette, and the cap on prop lights.
- `RoomWorld` applies it in two places. In `_ready` it sets the world: the Environment copy it already makes, the
  moonlight, and a vignette `CanvasLayer` at layer -1 (over the 3D, under every UI). On every room load it restyles the
  layout:
  - floor-level `GroundPatch`es become flagstones in the floor tint (`stone`, drawn by `stone_ground.gdshader`);
  - patches laid over the floor keep their own tint;
  - `WallBlock`s become masonry (`stone`, drawn by `stone_wall.gdshader`);
  - planks are never touched.

  The section scenes are not edited and keep their plain pieces. `stone` is a generic option of the core pieces, so a
  hand-made room may also set it itself.
- The cavern is procedural content built in code by `CaveBackdrop` from the floor rects and a seed taken from the
  floor's shape:
  - cliffs under every floor patch, and rock teeth under the open edges;
  - spires in a band round the room, with tips kept below the floor on the near (camera) side;
  - far walls and hanging teeth beyond the far side;
  - glows deep in the pit, blinking eyes, and drifting motes.

  All the rock is merged into one `ArrayMesh` (one draw call), drawn by `cave_rock.gdshader`, which sinks it to the
  void colour with depth.
- Cosmetic props carry their own placeholder colour and an optional light (`CosmeticProp.color`, `light_*`). The
  assembler adds the light in the group `prop_light`, and `RoomWorld` shows at most `max_prop_lights` of them.
- The edge and prologue rooms drop their hand-made void and glow planes: the cave replaces them.

**Amended** by
[dungeon scenery is flat drawings](dungeon-scenery-is-flat-pixel-drawings-on-the-3d-ground-with-the-walls-kept-as-invisible-collision.md):
walls are no longer turned to masonry (`wall_color` is removed); edge walls are not drawn and fog lies over them; inner walls are
[flat cut-outs](the-dungeon-look-is-one-biome-resource-per-depth-drawn-as-flat-unlit-cut-outs.md).

**Amended** by [glows are sprites](glows-are-stepped-additive-sprites-that-skip-shielded-drawings.md): what the player sees glowing round a prop is a
`GlowSprite` (`CosmeticProp.glow`), on every lamp; the prop lights and their cap stay for the cave rock.

**Amended** by [the dungeon look](the-dungeon-look-is-one-biome-resource-per-depth-drawn-as-flat-unlit-cut-outs.md): the look belongs to
the biome. `abyss_look.tres` is the forest's and the caves'; the sunlit depths and the boss room have their own
(`data/dungeon/biomes/*_look.tres`), pale fog with unlit rock (`cave_haze`), so `RoomWorld` applies light, fog, glow and
vignette at every room load, not once in `_ready`. The flagstones show only where a biome has no floor drawings.

**Amended** (2026-12-30, Trello #156): the forest has its own look, `data/dungeon/biomes/forest_look.tres`; `abyss_look.tres` is
the caves' alone. The owner found the forest's surroundings almost all dark: four glows lay anywhere round the room, often
hidden under it. With `AbyssLook.round_platform` on, the node-free `AbyssPlan` sets one red glow for every stretch of the
floor's edge, far enough out to be seen past the edge fog from the exploring camera, with rocks before it that show as dark
shapes, and spires in the gaps between two arms of a room. Glows and their rocks lie below the floor and beside it, so none is
ever drawn over the platform. All glows of a room are one MultiMesh, in every look, so more of them cost no draw calls (a
forest room: the same count as before, about 9% more triangles). Rejected: turning up the shared look (the caves would
change too) and a painted backdrop (the background stays 3D).

## Consequences

- An abyss is retuned from one file in the Inspector, without touching a section. A new section gets the look
  for free.
- Nothing here changes plans, fights, collisions or saves. The cave has no collision and is rebuilt identically from
  the floor's shape on Continue.
- The fight mist (`AbyssBackdrop`) takes the void colour from the look, so a depth fight blends into the cave.
- Rooms restyle at load, so a section opened in the editor still shows the plain pieces. Set `stone` on a piece to
  preview the look there.
- Prop lights are capped per room, because of the Compatibility renderer's 8 lights per mesh. Extra lights are hidden
  in the order the props were found.
