class_name StaticBatch
extends Node3D
## Merges the plain meshes under this node into a few big ones when the game runs, so a room made of hundreds of little
## boxes (the bakery's jars, bread, logs, pots) draws in a handful of calls instead (the web build is draw-call bound).
## Meshes that share a material (and a shadow setting) become one mesh. Left alone: a mesh under a node with a script
## (a candle's flame, the cauldron: something moves or changes it), a mesh with a see-through material and one that is
## hidden. The editor keeps every part as authored; only the running game merges. Presentation only: collision
## shapes, lights, labels and particles stay where they are.

## Skip the merge (the parts keep drawing one by one): for comparing.
@export var enabled: bool = true

var _batched: int = 0
var _created: int = 0


func _ready() -> void:
	if enabled and not Engine.is_editor_hint():
		merge.call_deferred()


## How many meshes were merged, and into how many (read by tests).
func merged_count() -> int:
	return _batched


func result_count() -> int:
	return _created


## Merges now (the parts must have their final transforms).
func merge() -> void:
	var groups: Dictionary[String, Group] = {}
	for part: MeshInstance3D in _plain_meshes(self):
		var transform_here: Transform3D = global_transform.affine_inverse() * part.global_transform
		var placed: bool = false
		for surface: int in part.mesh.get_surface_count():
			var material: Material = _material_of(part, surface)
			if material == null or _is_see_through(material) or not _is_triangles(part.mesh, surface):
				continue
			var key: String = "%d/%d" % [material.get_instance_id(), part.cast_shadow]
			if not groups.has(key):
				var made := Group.new()
				made.material = material
				made.shadows = part.cast_shadow
				groups[key] = made
			(groups[key] as Group).add(part.mesh, surface, transform_here)
			placed = true
		if placed and _all_surfaces_taken(part):
			_batched += 1
			part.queue_free()
	for key: String in groups:
		var group: Group = groups[key]
		if group.is_empty():
			continue
		var merged := MeshInstance3D.new()
		merged.mesh = group.build()
		merged.material_override = group.material
		merged.cast_shadow = group.shadows as GeometryInstance3D.ShadowCastingSetting
		add_child(merged)
		_created += 1


## The meshes under [param node] that nothing scripted owns, in tree order.
func _plain_meshes(node: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for child: Node in node.get_children():
		if child is Node3D and not (child as Node3D).visible:
			continue
		if child.get_script() != null:
			continue
		var part: MeshInstance3D = child as MeshInstance3D
		if part != null and part.mesh != null and part.get_script() == null:
			found.append(part)
		found.append_array(_plain_meshes(child))
	return found


func _material_of(part: MeshInstance3D, surface: int) -> Material:
	if part.material_override != null:
		return part.material_override
	var own: Material = part.get_surface_override_material(surface)
	return own if own != null else part.mesh.surface_get_material(surface)


func _all_surfaces_taken(part: MeshInstance3D) -> bool:
	for surface: int in part.mesh.get_surface_count():
		var material: Material = _material_of(part, surface)
		if material == null or _is_see_through(material) or not _is_triangles(part.mesh, surface):
			return false
	return true


## Only an [ArrayMesh] can hold lines or points (and only it can be asked); boxes, spheres and cylinders are triangles.
func _is_triangles(mesh: Mesh, surface: int) -> bool:
	var custom: ArrayMesh = mesh as ArrayMesh
	if custom != null:
		return custom.surface_get_primitive_type(surface) == Mesh.PRIMITIVE_TRIANGLES
	return mesh is PrimitiveMesh


func _is_see_through(material: Material) -> bool:
	var standard: BaseMaterial3D = material as BaseMaterial3D
	return standard == null or standard.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
			or standard.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED


## The triangles of every surface that shares one material.
class Group:
	extends RefCounted
	var material: Material
	var shadows: int = 0
	var _vertices: PackedVector3Array = PackedVector3Array()
	var _normals: PackedVector3Array = PackedVector3Array()
	var _uvs: PackedVector2Array = PackedVector2Array()
	var _indices: PackedInt32Array = PackedInt32Array()

	func is_empty() -> bool:
		return _indices.is_empty()

	func add(mesh: Mesh, surface: int, at: Transform3D) -> void:
		var arrays: Array = mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if vertices.is_empty():
			return
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null \
				else PackedVector3Array()
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null \
				else PackedVector2Array()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
				else PackedInt32Array()
		var first: int = _vertices.size()
		var basis_normal: Basis = at.basis.inverse().transposed()
		for i: int in vertices.size():
			_vertices.append(at * vertices[i])
			_normals.append((basis_normal * normals[i]).normalized() if i < normals.size() else Vector3.UP)
			_uvs.append(uvs[i] if i < uvs.size() else Vector2.ZERO)
		if indices.is_empty():
			for i: int in vertices.size():
				_indices.append(first + i)
		else:
			for index: int in indices:
				_indices.append(first + index)

	func build() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vertices
		arrays[Mesh.ARRAY_NORMAL] = _normals
		arrays[Mesh.ARRAY_TEX_UV] = _uvs
		arrays[Mesh.ARRAY_INDEX] = _indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh
