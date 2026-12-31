@tool
class_name RoundArena
extends Node3D
## A round floor ([RoundFloor]) as a prefab (`round_arena.tscn`): instance it in a section whose way in comes from the
## south. Its Floor and Walls folders are the rows and blocks on the 1 m grid that the room's plan, the fights and the lint
## read; do not edit them, `tools/rooms/build_round_arena.gd` writes them. What is seen follows the circle: the ground is
## cut along it here (in the editor too), and [RoomWorld] lays edge, fog and far wall row along it. A ring of smooth
## collision stands a hair in front of the blocks, so the witch slides along a curve and not along steps.

const RING_PIECES := 72
## Metres the ring stands before the blocks.
const RING_BEFORE := 0.05

## Metres from the middle to the end of the widest row. The builder writes it with the rows.
@export_range(6.0, 40.0, 1.0) var radius: float = 14.0
## Width of the way in, in metres: the corridor's.
@export_range(4.0, 8.0, 2.0) var opening_width: float = 6.0


func _ready() -> void:
	cut_ground()
	if not Engine.is_editor_hint():
		_add_ring()


## The shape where it stands in the room; only in the tree.
func get_shape() -> RoundFloor:
	return RoundFloor.make(Vector2(global_position.x, global_position.z), radius, opening_width * 0.5)


func get_patches() -> Array[GroundPatch]:
	var found: Array[GroundPatch] = []
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		if node is GroundPatch:
			found.append(node as GroundPatch)
	return found


func get_blocks() -> Array[WallBlock]:
	var found: Array[WallBlock] = []
	for node: Node in find_children("*", "StaticBody3D", true, false):
		if node is WallBlock:
			found.append(node as WallBlock)
	return found


## Cuts the drawn ground of the rows along the circle. A patch makes its whole rect again when its look changes, so the
## room asks for this once its look is on.
func cut_ground() -> void:
	var outline: PackedVector2Array = RoundFloor.make(Vector2.ZERO, radius, opening_width * 0.5).outline()
	for patch: GroundPatch in get_patches():
		var half: Vector2 = patch.size * 0.5
		var at := Vector2(patch.position.x, patch.position.z)
		var square := PackedVector2Array([at - half, at + Vector2(half.x, -half.y), at + half, at + Vector2(-half.x, half.y)])
		var points := PackedVector3Array()
		var uvs := PackedVector2Array()
		var normals := PackedVector3Array()
		for part: PackedVector2Array in Geometry2D.intersect_polygons(square, outline):
			for index: int in _facing_up(part):
				points.append(Vector3(part[index].x - at.x, 0.0, part[index].y - at.y))
				uvs.append((part[index] - at + half) / patch.size)
				normals.append(Vector3.UP)
		if points.is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_NORMAL] = normals
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		patch.mesh = mesh


## The triangles of [param part] (x, z), clockwise seen from above: Godot's front side.
static func _facing_up(part: PackedVector2Array) -> PackedInt32Array:
	var indices: PackedInt32Array = Geometry2D.triangulate_polygon(part)
	for i: int in range(0, indices.size(), 3):
		var a: Vector2 = part[indices[i]]
		if (part[indices[i + 1]] - a).cross(part[indices[i + 2]] - a) < 0.0:
			var swapped: int = indices[i + 1]
			indices[i + 1] = indices[i + 2]
			indices[i + 2] = swapped
	return indices


func _add_ring() -> void:
	var shape: RoundFloor = RoundFloor.make(Vector2.ZERO, radius, opening_width * 0.5)
	var inner: float = shape.wall_radius() - RING_BEFORE
	var ring := RoundWall.new()
	ring.name = &"Ring"
	var way_in: float = opening_width * 0.5 - RoundFloor.WALL
	for i: int in RING_PIECES:
		var angle: float = TAU * (i + 0.5) / RING_PIECES
		var middle := Vector2(sin(angle), cos(angle)) * inner
		var length: float = TAU * inner / RING_PIECES
		if middle.y > 0.0 and absf(middle.x) < way_in + length * 0.5:
			continue
		var box := BoxShape3D.new()
		box.size = Vector3(length + 0.05, 2.0, RoundFloor.WALL)
		var piece := CollisionShape3D.new()
		piece.shape = box
		var out: Vector2 = middle.normalized() * (inner + RoundFloor.WALL * 0.5)
		piece.position = Vector3(out.x, 1.0, out.y)
		piece.rotation.y = angle
		ring.add_child(piece)
	add_child(ring, false, Node.INTERNAL_MODE_BACK)
