@tool
class_name BossPlaces
extends Node3D
## The marked places of the boss section, on its `Places` folder: where the corridor starts and ends and the middle of
## the arena, for whatever follows the witch on her way to the boss ([BossApproach]). The Pentagram and the Boss stand in
## the same folder: move them there.

@export var corridor_start: Marker3D
@export var corridor_end: Marker3D
@export var arena_centre: Marker3D
@export var arena: RoundArena


## The way as it lies in the room; only in the tree. Null while a marker is missing.
func get_approach() -> BossApproach:
	if corridor_start == null or corridor_end == null or arena_centre == null or arena == null:
		return null
	var approach := BossApproach.new()
	approach.start = _ground(corridor_start)
	approach.end = _ground(corridor_end)
	approach.arena_centre = _ground(arena_centre)
	approach.arena_radius = arena.radius
	approach.half_width = arena.opening_width * 0.5
	return approach


func _get_configuration_warnings() -> PackedStringArray:
	if corridor_start == null or corridor_end == null or arena_centre == null or arena == null:
		return PackedStringArray(["Set the three markers and the arena."])
	return PackedStringArray()


static func _ground(node: Node3D) -> Vector2:
	return Vector2(node.global_position.x, node.global_position.z)
