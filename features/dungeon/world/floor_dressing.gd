class_name FloorDressing
extends Node3D
## Lays the drawn tiles of a [FloorTileSet] over a room's floor: base tiles replace the floor patches' material,
## the edge lip and the overlays are flat meshes just above, so they also work over the flagstone shader when only
## they are drawn. An empty set touches nothing. Looks only: built from the room seed, never saved.

## Height of the lip strips and of the overlays above the floor, against z-fighting.
const LIP_HEIGHT := 0.012
const OVERLAY_HEIGHT := 0.014
## Depth of the lip strip, inward from the floor's edge.
const LIP_DEPTH := 1.0
const TILES_SHADER: Shader = preload("res://features/dungeon/world/floor_tiles.gdshader")
const FLAT_SHADER: Shader = preload("res://features/dungeon/world/floor_flat.gdshader")

## Each dressed patch and the material_override it had before.
var _patches: Array[GroundPatch] = []
var _originals: Array[Material] = []
var _base_material: ShaderMaterial
var _meshes: Array[MeshInstance3D] = []


## Dresses [param patches] (the floor-level ones only) with [param tiles]. Call with the patches in the tree.
func apply(patches: Array[GroundPatch], tiles: FloorTileSet, seed_value: int) -> void:
	clear()
	if tiles == null or tiles.is_empty() or patches.is_empty():
		return
	var floors: Array[Rect2] = []
	for patch: GroundPatch in patches:
		floors.append(_rect_of(patch))
	var tint: Color = Color.WHITE.lerp(patches[0].tint, tiles.tint_strength)
	var base: Array[SceneryArt] = tiles.room_base(seed_value)
	if not base.is_empty():
		_apply_base(patches, floors, base, tiles.tint_strength, seed_value)
		_base_material.set_shader_parameter(&"own_light", tiles.own_light)
	if tiles.has_lip():
		_add_lip(floors, tiles.lip, tint)
	var overlays: Array[SceneryArt] = tiles.drawn_overlays()
	if not overlays.is_empty():
		_add_overlays(floors, overlays, tiles.overlay_chance, tint, seed_value)


## Gives every patch its own material back and frees the flat meshes.
func clear() -> void:
	for i: int in _patches.size():
		# A patch that rebuilt its material meanwhile keeps the new one.
		if is_instance_valid(_patches[i]) and _patches[i].material_override == _base_material:
			_patches[i].material_override = _originals[i]
	_patches.clear()
	_originals.clear()
	_base_material = null
	for mesh: MeshInstance3D in _meshes:
		if is_instance_valid(mesh):
			mesh.queue_free()
	_meshes.clear()


## True while drawn tiles replace the floor's own look.
func has_base() -> bool:
	return _base_material != null


## True while something of the set is on the floor.
func is_active() -> bool:
	return _base_material != null or not _meshes.is_empty()


func _apply_base(patches: Array[GroundPatch], floors: Array[Rect2], base: Array[SceneryArt], tint_strength: float,
		seed_value: int) -> void:
	var images: Array[Image] = []
	for art: SceneryArt in base:
		var image: Image = _tile_image(art)
		if image != null:
			images.append(image)
	if images.is_empty():
		return
	var layers := Texture2DArray.new()
	if layers.create_from_images(images) != OK:
		push_warning("FloorDressing: could not build the tile array")
		return

	var bounds: Rect2 = floors[0]
	for rect: Rect2 in floors:
		bounds = bounds.merge(rect)
	var origin := Vector2i(floori(bounds.position.x), floori(bounds.position.y))
	var size: Vector2i = Vector2i(ceili(bounds.end.x), ceili(bounds.end.y)) - origin
	var indices := PackedByteArray()
	indices.resize(size.x * size.y)
	for y: int in size.y:
		for x: int in size.x:
			indices[y * size.x + x] = FloorTilePlan.variant(origin + Vector2i(x, y), seed_value, images.size())
	var cells := ImageTexture.create_from_image(
			Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, indices))

	# One material for the whole floor: the dungeon's floor patches share their tint.
	_base_material = ShaderMaterial.new()
	_base_material.shader = TILES_SHADER
	_base_material.set_shader_parameter(&"tiles", layers)
	_base_material.set_shader_parameter(&"cells", cells)
	_base_material.set_shader_parameter(&"origin", Vector2(origin))
	_base_material.set_shader_parameter(&"tint", Color.WHITE.lerp(patches[0].tint, tint_strength))
	for patch: GroundPatch in patches:
		_patches.append(patch)
		_originals.append(patch.material_override)
		patch.material_override = _base_material


## The drawing as a 32x32 RGBA8 image with mipmaps, or null when it cannot be read.
func _tile_image(art: SceneryArt) -> Image:
	var source: Image = art.texture.get_image()
	if source == null:
		push_warning("FloorDressing: no image for tile '%s'" % art.id)
		return null
	var image: Image = source.duplicate() as Image
	if image.is_compressed() and image.decompress() != OK:
		push_warning("FloorDressing: cannot decompress tile '%s'" % art.id)
		return null
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	var side: int = SceneryArt.PIXELS_PER_METRE
	if image.get_size() != Vector2i(side, side):
		push_warning("FloorDressing: tile '%s' is %s, resized to %dx%d" % [art.id, image.get_size(), side, side])
		image.resize(side, side, Image.INTERPOLATE_NEAREST)
	image.generate_mipmaps()
	return image


## Strips along every edge of the floor, the drawing's bottom row at the drop. Where two edges meet in an outer
## corner both strips are cut at 45 degrees, so they never lie on top of each other.
func _add_lip(floors: Array[Rect2], lip: SceneryArt, tint: Color) -> void:
	var runs: Array[FloorTilePlan.EdgeRun] = FloorTilePlan.edge_runs(floors)
	# Which way the edges leaving each corner point face.
	var corners: Dictionary[Vector2i, Array] = {}
	for run: FloorTilePlan.EdgeRun in runs:
		for end: Vector2 in [run.from, run.to]:
			var key := Vector2i((end * 1000.0).round())
			if not corners.has(key):
				corners[key] = []
			corners[key].append(run.outward)

	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	for run: FloorTilePlan.EdgeRun in runs:
		# The drawing's left-to-right along the edge: east on the south edge, turned with it for the others.
		var along := Vector2(run.outward.y, -run.outward.x)
		var start: Vector2 = run.from if (run.to - run.from).dot(along) > 0.0 else run.to
		var finish: Vector2 = run.to if start == run.from else run.from
		var length: float = start.distance_to(finish)
		var cut: float = minf(LIP_DEPTH, length * 0.5)
		var start_cut: float = cut if corners[Vector2i((start * 1000.0).round())].has(-along) else 0.0
		var finish_cut: float = cut if corners[Vector2i((finish * 1000.0).round())].has(along) else 0.0
		var inward: Vector2 = -run.outward * LIP_DEPTH
		var u: float = fposmod(start.dot(along), 1.0)
		_add_quad(points, uvs, LIP_HEIGHT,
				[start + inward + along * start_cut, finish + inward - along * finish_cut, finish, start],
				[Vector2(u + start_cut, 0.0), Vector2(u + length - finish_cut, 0.0),
						Vector2(u + length, 1.0), Vector2(u, 1.0)])
	_add_mesh(points, uvs, lip, tint)


## One square quad per chosen square that lies wholly on floor, one mesh per drawing.
func _add_overlays(floors: Array[Rect2], overlays: Array[SceneryArt], chance: float, tint: Color,
		seed_value: int) -> void:
	var points: Array[PackedVector3Array] = []
	var uvs: Array[PackedVector2Array] = []
	for i: int in overlays.size():
		points.append(PackedVector3Array())
		uvs.append(PackedVector2Array())
	for cell: Vector2i in FloorTilePlan.cells(floors):
		var pick: int = FloorTilePlan.overlay(cell, seed_value, overlays.size(), chance)
		if pick < 0 or not FloorTilePlan.is_covered(cell, floors):
			continue
		# A packed array taken out of an Array is a copy: put it back.
		var quad_points: PackedVector3Array = points[pick]
		var quad_uvs: PackedVector2Array = uvs[pick]
		var at := Vector2(cell)
		_add_quad(quad_points, quad_uvs, OVERLAY_HEIGHT,
				[at, at + Vector2.RIGHT, at + Vector2.ONE, at + Vector2.DOWN],
				[Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
		points[pick] = quad_points
		uvs[pick] = quad_uvs
	for i: int in overlays.size():
		_add_mesh(points[i], uvs[i], overlays[i], tint)


## Appends two triangles; corners go clockwise seen from above (the front face).
static func _add_quad(points: PackedVector3Array, uvs: PackedVector2Array, height: float, corners: Array[Vector2],
		corner_uvs: Array[Vector2]) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		points.append(Vector3(corners[i].x, height, corners[i].y))
		uvs.append(corner_uvs[i])


## A flat mesh in world coordinates showing [param art]; nothing without any point.
func _add_mesh(points: PackedVector3Array, uvs: PackedVector2Array, art: SceneryArt, tint: Color) -> void:
	if points.is_empty():
		return
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = FLAT_SHADER
	material.set_shader_parameter(&"art", art.texture)
	material.set_shader_parameter(&"tint", tint)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.top_level = true
	add_child(instance)
	_meshes.append(instance)


## The patch's footprint in world x/z.
static func _rect_of(patch: GroundPatch) -> Rect2:
	var half := Vector3(patch.size.x * 0.5, 0.0, patch.size.y * 0.5)
	var box: AABB = patch.global_transform * AABB(-half, half * 2.0)
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
