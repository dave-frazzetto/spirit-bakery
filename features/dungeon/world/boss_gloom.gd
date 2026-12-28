class_name BossGloom
extends Node3D
## The parasite's hold on the boss room: the dark round the boss, which pulls back once he is beaten, and the red growths
## ([member DungeonBiome.growths_flat], [member DungeonBiome.growths_standing]). Draws nothing yet.


func _init() -> void:
	name = &"BossGloom"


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
