@tool
class_name FloorTileSet
extends Resource
## The drawn tiles of the dungeon floor: 1 m squares of 32x32 pixels, in groups (grey stone, cold stone, warm
## earth). Every piece is a [SceneryArt]; with no drawing at all the floor keeps its flagstone shader.

## The kinds of ground. A room takes one group from its seed, and from it [member tiles_per_room] tiles that it
## uses for its whole floor, one picked per square.
@export var groups: Array[FloorTileGroup] = []
## How many tiles of its group a room uses (fewer when the group has fewer drawn).
@export_range(1, 16) var tiles_per_room: int = 3
## Edge tile where the floor ends at the drop, drawn for the south edge (turned for the others).
@export var lip: SceneryArt
## Flat drawings laid over some squares (moss, cracks, planks), transparent around.
@export var overlays: Array[SceneryArt] = []
## Share of the floor squares that get an overlay.
@export_range(0.0, 1.0, 0.01) var overlay_chance: float = 0.08
## Share of a tile shown in its own colours whatever the room's light (0 = only lit by the room, whose purple light
## turns every ground purple; 1 = flat, never lit).
@export_range(0.0, 1.0, 0.05) var own_light: float = 0.35
## How much the room's floor tint colours the drawings (0 = as drawn, 1 = fully multiplied by the tint).
@export_range(0.0, 1.0, 0.05) var tint_strength: float = 0.5

@export_group("Floor edge")
## What hangs below the floor where it ends at the drop ([FloorEdge]), 32 pixels wide: on the near side, on the left and
## right sides (each side its own drawing, never turned) and at the two near corners.
@export var edge_front: Array[SceneryArt] = []
@export var edge_left: Array[SceneryArt] = []
@export var edge_right: Array[SceneryArt] = []
@export var edge_corner_left: SceneryArt
@export var edge_corner_right: SceneryArt
## Small plants and stones standing on the rim, where the witch cannot walk.
@export var edge_plants: Array[SceneryArt] = []


## The floor tiles of the room with [param seed_value]: some tiles of one group, the same every time. Empty when
## no group has a drawn tile.
func room_base(seed_value: int) -> Array[SceneryArt]:
	var usable: Array[FloorTileGroup] = []
	var weights := PackedFloat32Array()
	for group: FloorTileGroup in groups:
		if group != null and group.weight > 0.0 and not group.drawn().is_empty():
			usable.append(group)
			weights.append(group.weight)
	var found: Array[SceneryArt] = []
	if usable.is_empty():
		return found
	var drawn: Array[SceneryArt] = usable[FloorTilePlan.weighted(weights, seed_value)].drawn()
	for index: int in FloorTilePlan.subset(drawn.size(), tiles_per_room, seed_value):
		found.append(drawn[index])
	return found


## The overlays that have a drawing.
func drawn_overlays() -> Array[SceneryArt]:
	return _drawn(overlays)


## True when the lip has a drawing.
func has_lip() -> bool:
	return lip != null and not lip.is_placeholder()


## True while nothing is drawn.
func is_empty() -> bool:
	for group: FloorTileGroup in groups:
		if group != null and not group.drawn().is_empty():
			return false
	return drawn_overlays().is_empty() and not has_lip()


static func _drawn(pieces: Array[SceneryArt]) -> Array[SceneryArt]:
	var found: Array[SceneryArt] = []
	for piece: SceneryArt in pieces:
		if piece != null and not piece.is_placeholder():
			found.append(piece)
	return found
