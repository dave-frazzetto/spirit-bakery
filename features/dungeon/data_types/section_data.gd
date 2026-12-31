class_name SectionData
extends Resource
## Designer metadata of one room section (ADR room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe).
## Lives as a sub-resource inside the section scene (the [RoomSection] root's `data`). Everything physical (footprint,
## sockets, doors, enemy and gathering slots) is read from the scene's nodes, so it cannot drift from this resource.

## What the section can be in a room. The generator asks for these names:
## `entry` (has the Spawn), `corridor` (two sockets, straight), `corner` (two sockets, bent), `hub` (three or more
## sockets), `chamber` (one socket, a dead end), `door` (one socket, one exit door with its guard), `feature` (one
## socket, the FeatureSpot of a perk room). A section may list several.
## (Typed Arrays, not PackedStringArrays: a web export drops the values of an exported PackedStringArray of a script
## resource inside a scene, which left every section without a role.)
@export var roles: Array[String] = []
## Labels: `shop` marks a feature section as a shopkeeper's chamber (SHOP rooms only, four giant columns round the
## FeatureSpot); the others (`gate`, `hall`, `den`) are free.
@export var tags: Array[String] = []
## How likely it is picked among the sections that fit.
@export_range(0.0, 10.0, 0.1) var weight: float = 1.0
## The node levels (map depth) this section may appear at.
@export_range(1, 99) var min_level: int = 1
@export_range(1, 99) var max_level: int = 99
## Metres kept free of every other section round this one, except past its sockets: a place that should lie alone.
@export_range(0.0, 20.0, 1.0) var margin: float = 0.0


func has_role(role: StringName) -> bool:
	return roles.has(String(role))
