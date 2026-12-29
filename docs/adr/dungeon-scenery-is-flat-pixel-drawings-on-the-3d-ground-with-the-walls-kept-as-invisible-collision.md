---
type: Architecture Decision Record
title: Dungeon scenery is flat pixel drawings on the 3D ground, with the walls kept as invisible collision
description: Dungeon edge walls are not drawn and dark fog lies over them, inner walls stay masonry, doors are gate drawings and the floor is 1 m pixel tiles in groups picked per room; walls still stop the witch; drawings are SceneryArt at 32 px per metre in the one palette, stand-ins kept in a placeholder folder.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-25T11:13:32Z
status: stable
lifecycle: accepted
deciders: []
---

# Dungeon scenery is flat pixel drawings on the 3D ground, with the walls kept as invisible collision

## Status

Accepted, amended by [the dungeon look](the-dungeon-look-is-one-biome-resource-per-depth-drawn-as-flat-unlit-cut-outs.md)
(end of the Decision).

## Context

The dungeon moves to the structure of Cult of the Lamb in pixel art: a flat 3D ground with flat 2D sprites standing on
it, under the same perspective follow camera. The masonry wall boxes and the box doors do not fit that look. The walls
are also the game's collision: the walk grid, `SectionInfo`, the room checks, saves and the sims all read them, and 66
sections place them. No art exists yet; the owner draws it in Pixelorama, one piece at a time. The renderer is
Compatibility, on the desktop and on phones.

## Decision

- **Walls stay, only their drawing goes.** `WallBlock.drawn = false` on every non-plank wall of a dungeon room. The
  bakery and the shop front are untouched. The ledge over the pit and the cave backdrop stay.
- **Fog lies where the edge walls were.** The node-free `EdgeFogPlan` sorts the walls: one with no floor beyond
  some side stands at the floor's edge, one with floor on every side is an inner wall. `EdgeFog` lays one flat sheet
  per edge wall (one MultiMesh, no per-frame work) in the void colour: solid over the wall, fading out over the floor
  with a drifting edge, and never reaching out over the pit, so the rock stays in view. Looks only, built at load,
  never saved. Tunables: `EdgeFogSettings` (`data/dungeon/scenery/edge_fog_settings.tres`).
- **Inner walls stay drawn** as low masonry (`EdgeFogSettings.inner_wall_color`): pillars and the walls between two
  joined sections. A fog band there would read as a gap in a floor that is whole.
  Amended (below); `inner_wall_color` is gone.
- **Gates replace the door boxes.** `GateView` draws the gate from the front, closed and open (amended: the side and low
  views are gone, [every door faces the camera](dungeon-doors-stand-on-the-far-wall-and-face-the-camera.md)).
  `ExitDoor`'s body, trigger, icon and guard logic are unchanged; an unused door slot is fogged over like the wall round it.
- **The floor is drawn 1 m tiles in groups.** `FloorTileSet` holds groups of tiles (grey stone, cold stone, warm
  earth: `FloorTileGroup`); a room takes one group from its seed and `tiles_per_room` tiles of it for its whole
  floor (`FloorTilePlan`, `FloorDressing`), plus an optional edge lip and overlays. `own_light` shows a share of a
  tile in its own colours whatever the room's purple light. The flagstone cracks laid over the floor are hidden
  while tiles are the floor. With nothing drawn the floor is the flagstone shader.
- **Stand-in drawings.** The floor tiles started as drawings made by script, marked by a `placeholder` folder.
  Superseded by [the fingerprint list](art-ownership-is-a-list-of-fingerprints-of-the-files-claude-drew.md): no such
  folder, and the report says whose each drawing is.
- **One palette.** Every art asset uses only the colours of `concept_art/color_palette/spirit-bakery.gpl` (owner
  rule). Builder scripts take colours by name through `tools/art/art_palette.gd`; the report warns about a dungeon
  drawing with a colour outside it.
- **Standing scenery is lit.** `scenery.gdshader` (the gates) is lit like the ground. Characters stay unlit at full
  colour. Superseded by
  [the art rules](dungeon-art-on-the-platform-is-flat-unlit-pixel-sprites-in-the-3d-world.md): platform art is unlit; the
  shader changes in a later slice.
- **32 pixels per metre, nearest filtering, one resource per drawing.** A `SceneryArt` has a fixed size in pixels and an
  optional texture. With no `texture` it is a labelled box.
  `tools/art/art_report.gd` lists every drawing with its size, file and property. A drawing is never rescaled
  (base floor tiles excepted).
- New textures import without VRAM compression on first 3D use (`importer_defaults/texture` in `project.godot`).

**Amended** by [the dungeon look](the-dungeon-look-is-one-biome-resource-per-depth-drawn-as-flat-unlit-cut-outs.md): each biome has its
own floor, gates, walls and fog. Fog lies over the far, left and right edges and unused doors, no longer one flat sheet per wall but
drifting layers made from the distance to the border, which melt away over the pit; the far edge also gets a row of low walls, the near edge hangs down. Inner walls are cut-outs and columns, not masonry. Floor and gates are unlit; `own_light`,
the plank overlay and the old edge lip are gone, patches of other ground and light shafts are new.

## Consequences

- The owner replaces a placeholder by saving a PNG and setting `texture` in the Inspector, with no code.
- Collision, generation, saves, sims and the route are unchanged, and old saves stay valid.
- First tried and rejected by the owner on screenshots: a seeded rim of standing pieces along every wall (a closed
  row of small stones plus taller accents). As plain boxes it read as clutter; the fog replaced it.
- Art made before the palette rule (the Strange Creature) is off palette; the report says so until it is redrawn.
- Extends [cosmetic props from seeded slots](cosmetic-props-dress-stitched-rooms-from-seeded-slots-after-the-plan-check.md)
  and supersedes the masonry walls of [the abyss look](the-abyss-look-is-one-resource-roomworld-applies-to-every-room-at-load.md)
  (its `wall_color` is removed); the rest of the look stands. In
  [fights staged in depth](fights-are-staged-in-depth-with-a-still-home-shot-enemy-turn-camera-shots-and-2d-card-flights-through-combatstage.md)
  the gate drawing now fades, while the door's map icon and the pentagram never do.
- Rejected: removing the wall nodes and rebuilding collision (touches every rule that reads them); Sprite3D per piece
  (one draw call each); fog reaching out over the pit (it hid the rock); fog over inner walls (dark holes in the floor).
