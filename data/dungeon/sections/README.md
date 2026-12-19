# Room sections

The building blocks of the stitched rooms (PRD `stitched-room-interiors`, ADR
`room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe`). A node whose `MapNodeData.recipe` is set gets
a room assembled from these at run time; the generator picks sections by role, joins them at sockets and fills the doors,
enemies and gathering spots.

## Adding a section

1. New scene, root `RoomSection` (script `features/dungeon/world/room_section.gd`), a `SectionData` in its `data`
   (roles, tags, weight, level range). Roles: `entry`, `corridor`, `corner`, `hub`, `chamber`, `door`, `feature`.
2. Origin = middle of the footprint. One `GroundPatch` (the footprint) with **even** sizes: every corner is on the 1 m grid.
3. Walls (`WallBlock`) stand **inside** the footprint, 0.5 m thick: four 0.5 m corner blocks and side walls with a **gap at
   every socket** (and 3 m at a door). Never put a wall on the boundary line itself.
4. `SectionSocket` (facing = the way out, north is -z; width 4, 6 or 8) on the boundary, at the middle of the gap. Two
   sockets join when they face each other and have the same width. Corridors and corners have two sockets, hubs three or four,
   chambers, door bays and feature chambers exactly one.
5. Props: `GatheringSpot` (group `well_candidate`: a sacrificial well may replace it; `feature_gather`: always kept),
   `WorldEnemy` OPTIONAL (group `blocker`: stands in a gate that closes the way), a door bay holds one `ExitDoor` (slot 0, the
   wall side turned to face the room) and its GUARD `WorldEnemy` (door_slot 0); the feature chamber holds the `FeatureSpot`;
   an entry holds a `Spawn` marker and a gathering spot within 5.5 m of it, and no enemies.
   A gathering spot has `presses = 1` and two yields: one basic (flour or butter; an entry barrel flour and sugar)
   and one special (ADR `dungeon-balance-targets-a-first-boss-win-around-day-6`: a run gathers about 30).
6. Add the scene to `data/dungeon/section_library.tres` and raise its `version` (a saved run stores it: rooms regenerate
   differently once the library changes, so an older run is dropped).

The section linter (`SectionLint`) shows the problems as configuration warnings on the root in the editor, and
`tests/unit/test_section_library.gd` fails on any section that breaks a rule. `tools/rooms/build_sections.py` writes the
starter set (`python3 tools/rooms/build_sections.py` from the project root; it overwrites this folder's scenes, so use it
only to regenerate the starter set, or copy a section's scene before editing it by hand).

## Looking at a room

```sh
godot --path . res://tools/rooms/shoot_room.tscn -- stitch /tmp/shots n3a_altar 7   # node, run seed -> overview + spawn PNGs
```

The debug menu's Dungeon tab shows the live room's seed and rebuilds the room from one.
