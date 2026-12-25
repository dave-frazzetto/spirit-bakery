@tool
class_name FloorTileGroup
extends Resource
## Floor tiles that belong together (cold stone, warm earth): a room takes its floor from one group only.

## Stable id.
@export var id: StringName
## Name shown in reports.
@export var display_name: String
## The group's interchangeable tiles. Only the drawn ones are used.
@export var tiles: Array[SceneryArt] = []
## Relative chance that a room takes this group (0 = never).
@export_range(0.0, 10.0, 0.05) var weight: float = 1.0


## The tiles that have a drawing.
func drawn() -> Array[SceneryArt]:
	var found: Array[SceneryArt] = []
	for piece: SceneryArt in tiles:
		if piece != null and not piece.is_placeholder():
			found.append(piece)
	return found
