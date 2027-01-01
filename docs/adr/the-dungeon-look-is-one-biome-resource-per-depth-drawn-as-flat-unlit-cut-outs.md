---
type: Architecture Decision Record
title: The dungeon look is one biome resource per depth, drawn as flat unlit cut-outs over the invisible walls
description: 'How the dungeon look is built: RoomWorld picks a DungeonBiome from the map node at every load and never saves it; platform drawings are unlit cut-outs over the undrawn collision walls, giant columns face the screen, infected versions are picked by place, decorations leave in fights, pale fog replaces a painted background, and the boss''s dark is a uniform that pulls back.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-29T00:24:45Z
status: stable
lifecycle: accepted
deciders: []
---

# The dungeon look is one biome resource per depth, drawn as flat unlit cut-outs over the invisible walls

## Status

Accepted. Builds [the three biomes](the-dungeon-has-three-natural-biomes-by-depth-and-nothing-in-its-structure-looks-built.md)
(Trello #138). Supersedes [the inner walls and giant pillars](inner-walls-are-flat-drawn-pieces-and-big-blocks-are-giant-pillars-that-turn-see-through.md);
its see-through rule lives on here.

## Context

Every room had one dark look, box-shaped wall pieces and square pillars. The owner wants three natural zones of flat drawings
in the 2.5D world, more dressing, a readable fight, and today's 3D abyss as the background. Sections, saved runs,
collision and the sims must not notice.

## Decision

- **A biome is one resource.** `DungeonBiome` (`data/dungeon/biomes/`) names everything that makes a room look different:
  abyss look, floor and edge, edge fog, walls and columns, gates, clusters, birds, brightness.
  `DungeonBiomes` picks it from the map node (level, or the final room) at every room load. It is never in a
  plan, a recipe or a save, so seeds, saved runs and sections are untouched.
- **Dressing parts.** `RoomWorld` hands one `SceneryContext` to small nodes (`FloorEdge`, `ClusterField`, `BiomeAir`,
  `BossGloom`), each with `build`, `clear` and `warm_up`. What goes where comes from node-free, seeded plans.
- **Unlit cut-outs over the invisible walls.** `WallBlock`s stay the undrawn collision. Floor, walls and gates are unlit and
  dimmed only by a brightness (biome times room). Low walls are rows of upright pieces, one per 0.5 m along z; the far edge
  of the floor gets a row, the near edge hangs down and ends in a ragged lip that is only to look at.
- **The left, right and far edges sink into living fog in every biome** (amended 2026-12-29, owner: first bring back the black
  fog, then make it real fog instead of a flat sheet), black in the forest and the caves, pale in the sunlit depths and the
  boss room. `EdgeFogPlan` gives a grid of points their distance to the fogged borders and to the floor, `EdgeFog` draws that
  one mesh as a few layers above each other, and its shader makes drifting wisps that melt away over the pit. Rejected: one
  sheet per wall (it ended in straight cuts wherever a room narrows) and Godot's volumetric fog (not in the Compatibility
  renderer). `FloorEdge` draws no lip or hanging piece at fogged sides (`EdgeFogSettings.at_sides`); a few of the floor's edge
  plants stand at the fog's inner edge (`FloorEdgePlan.through_fog`).
- **The sunlit platform is thick** (amended 2026-12-30, owner: a big piece of ground, not a thin sheet). `FloorTileSet.edge_thickness`
  puts a drawn band of soil under the near border, 1.75 m in the sunlit depths and the boss room, 0 (as before) in the forest and
  the caves. It is flat drawings in the hanging mesh, so it costs no draw call and takes the boss's dark; its underside
  rises towards fogged corners. New ragged pieces hang at its foot, as the old ones carry grass, which looked like a second
  lawn there. The rock teeth of the abyss look are off in both: they poked through the band. Rejected: a modelled or
  textured cliff (not flat art) and a band at the sides (the fog covers them).
- **No shapes in the screen's corners** (amended 2026-12-30, owner). The first version had dark grass, rock and roots close to
  the camera in up to three corners, a set per biome. Next to the buttons and bars they read as decorated UI, so the
  drawings and the code are gone.
- **Light shafts fall from the top left** like all painted light (amended 2026-12-29), unlike in the concept art.
- **Columns face the screen.** A giant column is a foot, stacked shafts and a second trunk, turned to the screen about its foot,
  so it stands straight up in every camera. Its collision is a cylinder inside the block's square.
- **See-through.** Stretches of low wall and whole columns, foot included, fade while they hide the witch, a fighter or a near
  enemy, spot, feature or door (`SeeThroughRule`, `PillarSight` with its own fader). In a fight a column in the way leaves
  completely.
- **Infected versions.** A `SceneryArt` holds a clean, a light and a heavy drawing of one size. `InfectionPick` chooses by place,
  seed and the shares there; a missing version shows the clean one. The shares are one function of depth and distance to the
  boss, `InfectionSettings`, times the biome's `infection_multiplier` (0.5 in the forest and the caves, 1 elsewhere; amended
  2027-01-01, owner; the floor's squares keep their own share), and a drawing ticked `usable` (what the witch can use, gates) is always
  clean (amended 2026-12-30, owner).
- **Decorations leave in fights.** Whatever is in the group `fight_decor` fades to nothing with its shadow and glow, in every
  formation, and comes back. A new decoration only joins the group; collision stays, walk-in finds excepted.
- **Fog, not a painted background.** Forest and caves keep the dark 3D abyss, each with its own
  look file (the forest's shows more, see the amended [abyss look](the-abyss-look-is-one-resource-roomworld-applies-to-every-room-at-load.md)). The sunlit depths and the boss room are the same
  cave in pale fog, its rock unlit and vague; birds are faint shapes in it.
- **What flies in the sunlit depths is a shadow, small and far or huge and rare** (amended 2026-12-30, owner). The small birds
  are far away: they go along with only part of the witch's walk (`bird_follow`), so they slide by more slowly than the
  platform. Now and then one huge creature (crane, whale; 9 m, true size) crosses the screen, over the platform and
  everything on it like a cloud's shadow, or through the air beside it. `FlyoverPlan` keeps the time: random gaps, 60 seconds
  on average, going on from room to room because most rooms are left sooner, standing still in fights; one under way when a
  fight starts fades out. The one over the platform is drawn last without a depth test, so it dims all alike and never cuts
  through a column. None in the boss room. Rejected: small drawings enlarged (art is never rescaled) and huge ones only below
  the floor (the platform hides them).
- **The boss's dark is a uniform.** Lights cannot darken unlit art, so `BossGloom` darkens floor, gates, walls and the void
  round the boss in hard ragged steps, never characters or decorations. Beating him pulls it back; a resumed room reads the
  saved defeated list.
- **Drawings come from builders** in `tools/art/scenery/`, checked by `check_scenery.gd` and replaceable one file at a time.

## Consequences

- A designer retunes or adds a zone in the Inspector, without touching a section. A new section wall stays a multiple of 0.5 m.
- A room is built in one frame, so drawings, tile arrays and sheets are kept between rooms (dungeon README, "Room load time").
  In headless Chrome rooms load about as fast as before, with 15 to 20 draw calls more; no phone was measured.
- Two brightness worlds: glow is off in the pale rooms, so first use is warmed up with and without it.
- Walls and columns darken one drawing at a time in the boss room, the floor per pixel.
- Rejected: storing the biome in the plan (old runs would break); a painted sky, valley or silhouettes (owner); columns leaning
  like the other drawings (30 m of shaft would lean far back); half-faded columns in fights (two trunks read as a lattice); a
  test room first.
