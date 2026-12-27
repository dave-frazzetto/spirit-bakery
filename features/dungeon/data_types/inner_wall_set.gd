class_name InnerWallSet
extends Resource
## The drawings of the walls and giant pillars inside the dungeon's rooms, and how the pillars rise. The walls' boxes
## stay invisible collision. Every drawing is 64 pixels wide: a left end (16), a middle that repeats (32) and a right end
## (16); a wall one square (16 pixels) thick shows the outer halves of both ends. Edit
## `data/dungeon/scenery/inner_wall_set.tres`.

@export_group("Low walls")
## The flat top seen from above, 64x64: corners, edges and the repeating middle. Also the top of a pillar's foot.
@export var wall_top: SceneryArt
## The inside corners of the top, 16x16: each quarter is the corner where two walls meet.
@export var wall_bend: SceneryArt
## The face towards the camera; its height is the walls' height.
@export var wall_front: SceneryArt
## The faces to the left (lit) and to the right (in shadow), as seen when looking at them.
@export var wall_west: SceneryArt
@export var wall_east: SceneryArt

@export_group("Giant pillars")
## A wall block at least this wide and this deep (metres) is a giant pillar.
@export_range(0.5, 5.0, 0.25) var pillar_min_side: float = 1.5
@export var foot_front: SceneryArt
@export var foot_west: SceneryArt
@export var foot_east: SceneryArt
## The shaft over the foot, 64x64, repeated upwards. It stands [constant InnerWalls.SHAFT_INSET] metres inside the foot.
@export var shaft_front: SceneryArt
@export var shaft_west: SceneryArt
@export var shaft_east: SceneryArt
## How high the pillars rise, in metres: past the top of every view, so their end is never seen.
@export_range(4.0, 80.0, 1.0) var shaft_height: float = 30.0
## The shaft darkens in steps from this height to the next one, in metres.
@export_range(0.0, 20.0, 0.25) var dark_from: float = 0.75
@export_range(0.5, 40.0, 0.25) var dark_to: float = 4.75
## What the shaft's colours are multiplied by where it is darkest.
@export var dark_color: Color = Color(0.2, 0.16, 0.3)
## Share of the pillars that are broken off low instead of giant, for a room that feels crowded (0 = none).
@export_range(0.0, 1.0, 0.05) var short_share: float = 0.0
## Height of such a short pillar, in metres.
@export_range(1.0, 4.0, 0.5) var short_height: float = 1.5
## When a pillar turns see-through.
@export var see_through: SeeThroughSettings


## Every drawing of the set (a slot left empty is skipped).
func pieces() -> Array[SceneryArt]:
	var all: Array[SceneryArt] = [wall_top, wall_bend, wall_front, wall_west, wall_east, foot_front, foot_west, foot_east,
			shaft_front, shaft_west, shaft_east]
	return all.filter(func(art: SceneryArt) -> bool: return art != null)


## True when nothing is missing, so rooms can be built with it.
func is_complete() -> bool:
	return pieces().size() == 11 and see_through != null
