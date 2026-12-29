class_name WalkInFind
extends Node3D
## A walk-in find: a place made of several drawings ([FindPiece] children), each at its own depth, that the witch walks
## into. A [code]Solid[/code] body with small boxes at the feet of some of them is all that stops her; the gathering spot
## it stands round is a node of its own and is not touched. It leaves completely in a fight
## ([constant FightFader.DECOR_GROUP]), and fights pay its boxes no heed ([method RoomWorld] pushes the witch out of one
## afterwards). Which room gets one: [FindPicker].

## How deep a drawing's foot reaches on the ground, in metres.
const FOOT_DEPTH := 0.4
const SOLID_NAME := ^"Solid"

## How near a drawing the witch counts as having come to the find, in metres.
@export_range(0.2, 5.0, 0.1) var approach_distance: float = 1.3

## The [member FindData.id] it was built from.
var kind: StringName


func _init() -> void:
	add_to_group(FightFader.DECOR_GROUP)


func get_pieces() -> Array[FindPiece]:
	var out: Array[FindPiece] = []
	for child: Node in get_children():
		if child is FindPiece:
			out.append(child as FindPiece)
	return out


## The floor under each drawing (x, z), relative to this node.
func local_covers() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for piece: FindPiece in get_pieces():
		var width: float = piece.get_shadow_width()
		out.append(Rect2(piece.position.x - width * 0.5, piece.position.z - FOOT_DEPTH * 0.5, width, FOOT_DEPTH))
	return out


## The boxes of the [code]Solid[/code] body (x, z), relative to this node.
func local_boxes() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var body := get_node_or_null(SOLID_NAME) as Node3D
	if body == null:
		return out
	for child: Node in body.get_children():
		var shape := child as CollisionShape3D
		if shape != null and shape.shape is BoxShape3D:
			var size: Vector3 = (shape.shape as BoxShape3D).size
			var at: Vector3 = body.position + shape.position
			out.append(Rect2(at.x - size.x * 0.5, at.z - size.z * 0.5, size.x, size.z))
	return out


func world_covers() -> Array[Rect2]:
	return FindPicker.moved(local_covers(), _ground())


## True when [param at] is within [member approach_distance] of one of its drawings.
func is_near(at: Vector3) -> bool:
	return FindPicker.distance_to(world_covers(), Vector2(at.x, at.z)) <= approach_distance


## [param at] moved out of every box, [param radius] metres clear of it, by the shortest way.
func push_out(at: Vector3, radius: float) -> Vector3:
	var point := Vector2(at.x, at.z)
	for box: Rect2 in FindPicker.moved(local_boxes(), _ground()):
		var grown: Rect2 = box.grow(radius)
		if not grown.has_point(point):
			continue
		var exits: Array[Vector2] = [Vector2(grown.position.x, point.y), Vector2(grown.end.x, point.y),
				Vector2(point.x, grown.position.y), Vector2(point.x, grown.end.y)]
		var best: Vector2 = exits[0]
		for exit: Vector2 in exits:
			if point.distance_squared_to(exit) < point.distance_squared_to(best):
				best = exit
		point = best
	return Vector3(point.x, at.y, point.y)


## Each drawing takes the room's brightness and its share of the parasite where it stands.
func dress(context: SceneryContext) -> void:
	for piece: FindPiece in get_pieces():
		var at: Vector3 = piece.global_position
		piece.dress(context.infection_at(Vector2(at.x, at.z)), context.wall_brightness())


## Its place on the ground, also before it is in the tree.
func _ground() -> Vector2:
	var at: Vector3 = global_position if is_inside_tree() else position
	return Vector2(at.x, at.z)
