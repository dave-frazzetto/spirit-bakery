class_name ForegroundShapes
extends CanvasLayer
## A few dark, plain shapes close to the camera in the corners of the screen
## ([member DungeonBiome.foreground_left], [member DungeonBiome.foreground_right]). Only to look at. Draws nothing yet.


func _init() -> void:
	name = &"ForegroundShapes"
	# Over the 3D world, under the vignette (-1) and every UI.
	layer = -2
	# A fight fades the modulate of every shape under it.
	add_to_group(FightFader.DECOR_GROUP)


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
