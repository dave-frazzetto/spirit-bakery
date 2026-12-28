class_name BiomeAir
extends Node3D
## What moves in the air of a biome: the birds of the sunlit depths, faint shapes gliding through the pale fog
## ([member DungeonBiome.birds_left], [member DungeonBiome.bird_count]). Only to look at. Draws nothing yet.


func _init() -> void:
	name = &"BiomeAir"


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
