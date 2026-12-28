class_name FloorEdge
extends Node3D
## The soil, rock or grass hanging where a room's floor ends, and what grows on its rim ([FloorTileSet], group Floor
## edge). Only to look at: the floor's rects stay the walk and fight data. Draws nothing yet.


func _init() -> void:
	name = &"FloorEdge"


## Replaces what the last room had with [param context]'s.
func build(_context: SceneryContext) -> void:
	clear()


func clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


## Draws one of each of its materials under [param _holder], so their shaders are compiled ahead of play. Returns the
## materials to keep.
static func warm_up(_holder: Node3D, _at: Vector3, _facing: Basis) -> Array[Material]:
	return []
