# Room sections

The building blocks of the stitched rooms (PRD `stitched-room-interiors`, ADR
`room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe`). A node whose `MapNodeData.recipe` is set gets
a room assembled from these at run time; the generator picks sections by role, joins them at sockets and fills the doors,
enemies and gathering spots.

## Adding a section

1. New scene, root `RoomSection` (script `features/dungeon/world/room_section.gd`), a `SectionData` in its `data`
   (roles, tags, weight, level range). Roles: `entry`, `corridor`, `corner`, `hub`, `chamber`, `door`, `feature`, `boss`, `miniboss`.
2. Origin = middle of the footprint. One `GroundPatch` (the footprint) with **even** sizes: every corner is on the 1 m grid.
3. Walls (`WallBlock`) stand **inside** the footprint, 0.5 m thick: four 0.5 m corner blocks and side walls with a **gap at
   every socket** (and 3 m at a door). Never put a wall on the boundary line itself.
   Walls at the floor's edge are not drawn at run time: they stop the witch, and the fog on the floor's border hides them (`features/dungeon/README.md`,
   "Drawing the dungeon"; where one runs on between two floors it is drawn as a low wall), so these thickness and position rules still hold.
4. `SectionSocket` (facing = the way out, north is -z; width 4, 6 or 8) on the boundary, at the middle of the gap. Two
   sockets join when they face each other and have the same width. Corridors and corners have two sockets, hubs three or four,
   chambers, door bays, feature chambers, the boss section and dens exactly one.
5. Props: `GatheringSpot` (group `well_candidate`: a sacrificial well may replace it; `feature_gather`: always kept),
   `WorldEnemy` OPTIONAL (group `blocker`: stands in a gate that closes the way), a door bay holds one `ExitDoor` (slot 0) in its
   **far (north) wall, not rotated, so it faces the camera**, and its GUARD `WorldEnemy` (door_slot 0); its socket is on the south,
   west or east side, never the north, and the linter rejects a door anywhere else
   (ADR `dungeon-doors-stand-on-the-far-wall-and-face-the-camera`); the feature chamber holds the `FeatureSpot`;
   an entry holds a `Spawn` marker and a gathering spot within 5.5 m of it (of several, each room keeps one), and no enemies.
   The small pentagram that takes her home lies on the `Spawn`: 1.3 m round it stays free ground, spots keep 2 m and cosmetic slots 2.4 m off (`WayHome`, checked by the linter).
   A `GatheringSpot` is a place where a room may have one: `GatherPlanner` picks which stay and how often each can be used (ADR
   `one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total`). It carries no yields: what it gives is rolled by the room's depth when the room is built
   (`data/dungeon/ingredient_drop_settings.tres`, ADR `ingredients-have-a-rarity-and-gathering-spots-roll-them-by-room-depth`).
   The **boss section** (`boss_sanctum`, below) is the final room's destination and nothing else's: role `boss` ONLY (the generator offers it
   to the final node alone; the linter rejects any second role), one socket, one `WorldEnemy` with role BOSS whose `encounter` is the
   boss fight (the section names its own boss), exactly one `Pentagram`, no door, no feature. No other section may hold a boss or
   a pentagram. The **den** (`miniboss_den_*`) is the same idea for miniboss rooms (PRD `miniboss-rooms`): role `miniboss` ONLY, one
   socket, one `WorldEnemy` with role MINIBOSS (its `encounter` is a placeholder: the generator gives it a hard fight from the ramp's
   `as_miniboss` entries), no door, no feature, no pentagram; the generator offers it to MINIBOSS nodes alone and the linter rejects a
   MINIBOSS enemy anywhere else. A second boss section (another boss) is another scene with the role `boss`; `GenerationSettings.final_scenario`
   and `boss_min_depth` rule the final room around it.
   The **shop chambers** (`shop_*`, ADR `the-shopkeeper-stands-between-four-giant-columns-in-chambers-of-his-own`) are feature
   chambers with the tag `shop`: every SHOP room, the final one too, gets one of them and no other room does. The `FeatureSpot` is the
   middle of a square of four 1.5 m blocks (giant columns) and there is no other column; the linter checks it. Keep one chamber
   for each way in (north, east, south, west).
6. Cosmetic slots (optional): `CosmeticSlot` markers (floor or wall, biggest prop size, fill chance) where the generator may
   stand a dungeon prop of `data/dungeon/props/` (ADR `cosmetic-props-dress-stitched-rooms-from-seeded-slots-after-the-plan-check`).
   At most 8, on the ground, 2.5 m from sockets and 1.6 m from spots, enemies, doors, the spawn and the feature; the linter checks it.
   `build_sections.py` placed them in the starter set. A new prop is a `CosmeticProp` resource listed in `prop_library.tres`
   (`foot` makes it solid; its drawing is `art`, a `SceneryArt`; without one it is a white placeholder box with its name).
7. Add the scene to `data/dungeon/section_library.tres` and raise its `version` (a saved run stores it: rooms regenerate
   differently once the library changes, so an older run is dropped).

The section linter (`SectionLint`) shows the problems as configuration warnings on the root in the editor, and
`tests/unit/test_section_library.gd` fails on any section that breaks a rule. `tools/rooms/build_sections.py` wrote the
starter set; **do not rerun it**: it overwrites this folder's scenes, the library and the recipes, losing every edit since. Only `--only <start of the names>` is safe: it writes just those scenes (`--only shop_`).
To start from a section, copy its scene.

## The boss's corridor and arena

`boss_sanctum.tscn` is one hand-made scene: open it and edit it like any scene. Its folders:

| Folder | What is in it |
| --- | --- |
| `Corridor` | floor, two walls and the socket where the generated rooms join |
| `Arena` | the round floor (`round_arena.tscn`); do not edit its rows and blocks, `tools/rooms/build_round_arena.gd` writes them |
| `Places` | the corridor's start and end, the arena's middle, the `Pentagram` and the `Boss`: move them here. The boss stands on the pentagram, he rises out of it |
| `CameraPullBack` | how far the camera moves back in the arena, and where that begins |
| `Decorations` | the decorations, by place: `CorridorStart`, `CorridorMiddle`, `CorridorEnd`, `ArenaNorth` (the far side), `ArenaWest`, `ArenaEast`, `ArenaSouth` |

**To add a decoration:** drag `features/dungeon/world/scenery_piece.tscn` into a folder of `Decorations`, move it
(y stays 0) and pick a `Prop` from `data/dungeon/props/` (brings its glow, light and solid foot) or an `Art` from
`data/dungeon/scenery/` (only the drawing). You see it in the editor. `Parasite` picks the clean, the light or the
heavy version; `By Place` leaves it to the room, more often red the nearer it is to the boss. The game adds the shadow and takes the
piece away in fights. Move, copy or delete whatever is there: it is a first version. The linter warns (yellow triangle on the root, and
`test_section_library`) when solid ones leave no way 2 m wide, or stand within 1 m of the boss or the pentagram; the test also keeps
the places of the boss fight free.

What the first version keeps to: calm at the start (lantern, white flowers, snail shell), then bones, then more growths and eyes towards
the arena, irregular on both sides, about 3 m of the way free; in the arena groups along the edge with gaps, the tall hanging bones on
the far side, only low pieces near the camera. `BossGloom` adds its own growths round the boss (`standing_at` in
`data/dungeon/biomes/boss_room.tres`): leave those spots free. Each piece costs 2 draw calls, 3 with an eye.

Grass, edge plants, floor squares, fog and the far wall row still come by themselves. Only a change of floors, walls, the socket or
the boss needs a higher `version` in the library; decorations do not. `margin` in the section's `data` keeps other rooms away.

## Looking at a room

```sh
godot --path . res://tools/rooms/shoot_room.tscn -- stitch /tmp/shots n3a_altar 7   # node, run seed -> overview + spawn PNGs
```

The debug menu's Dungeon tab shows the live room's seed and rebuilds the room from one.

## Packed builds

A web export drops the values of an exported `PackedStringArray` on a script resource inside a scene, so `SectionData.roles` and `tags` are typed `Array[String]` (`roles = Array[String](["chamber"])` in the `.tscn`). Keep it that way for any new array on a section resource, and run `GODOT=... scripts/smoke_pack.sh` after changing how sections or rooms are loaded: it exports a `.pck` and plays the debug "skip to first generated room" flow from the pack alone.

## Tuning the generator

All numbers of the generator are in `data/dungeon/generation_settings.tres` (`GenerationSettings`, ADR `generation-parameters-live-in-one-settings-file-by-room-scenario-and-progression`):

- **Scenarios** (one per room kind: cauldron, campfire, altar, shop, miniboss; a kind without one has no table and no room), each a list of **rows** (`RoomStage`) by map level. A row applies from its `from_level` until the next row starts, so progression is "which row is the node's level in".
- A row sets: `fights` (min / max; all guards of the doors count as ONE fight, the rest are optional enemies), `gather_spots` (gathering spots in all: one at the entrance, the feature's, the rest on side paths; the well not counted), `gather_total` (ingredients they give together, one per use), `well_chance` (at most one well, it takes the place of a spot), `cosmetic_density` (scales every cosmetic slot's chance), and the room's shape (`door_connectors`, `feature_connectors`, `extra_legs`, `hub_chance`, `blocker_chance`, `exit_blocker_chance`).
- `final_scenario` is the final room's own table (one set of rows by level, its `kind` ignored; empty = the table of the node's own kind): the boss is one fight, `fights` minus one are optional enemies, `well_chance` 1.0 means the final room always has a well, `feature_connectors` is the way to the boss section. `boss_min_depth` is how deep that lies.
- The settings also hold how often one spot can be used (`spot_uses`), what makes a place worth a spot (`spot_*`), the checks (`feature_min_depth`, the first-view box, `clearance_*`) and `max_attempts` / `leg_attempts`.
- To give deeper rooms other numbers, add a row with a higher `from_level` to the scenario. To make campfire rooms different from altar rooms, edit their scenarios.
- What the spots give per room and per run, by rarity, and the rooms with too few places: `godot --headless --path . -s tools/rooms/gathering_report.gd -- 300`.
- After a change print what it gives: `godot --headless --path . -s tools/rooms/generation_report.gd -- 200` (averages per level, kind and door count: fights, spots, wells, sections, props, retries, failures, different layouts, the side the doors are entered from, doors not facing the camera). Retuning drops a saved run on Continue (the table is part of the room fingerprint).
