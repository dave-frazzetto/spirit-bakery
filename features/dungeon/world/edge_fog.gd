class_name EdgeFog
extends Node3D
## The fog a room's edges sink into: one flat mesh over every place the fog can reach, drawn a few times one above the
## other by one shader. Only the lowest layer has a mesh over the floor: the others would be clear there. Each point of
## the mesh knows how far it is from the fogged borders ([EdgeFogPlan]); the shader makes the drifting fog from that. Two
## draw calls, no per-frame work here. World coordinates.

const SHADER: Shader = preload("res://features/dungeon/world/edge_fog.gdshader")
## Above the floor's own overlays, so the lowest layer never flickers against them.
const LIFT := 0.04
## Draws the upper layers after the lowest one, wherever the camera is: farther than any room is wide, in metres.
const UPPER_AFTER := 1000.0
const NOISE_PIXELS := 128

static var _noise: Texture2D


func _init() -> void:
	top_level = true


## Replaces the fog with the one along [param borders] (without the near ones: the drop hangs there), clear of the
## openings of [param gates]. The fog of [param rounds] follows their circle (their rows are not in [param floors]).
func build(borders: Array[FloorEdgePlan.Run], floors: Array[Rect2], gates: Array[Rect2], settings: EdgeFogSettings,
		void_color: Color, rounds: Array[RoundFloor] = []) -> void:
	clear()
	if settings == null or settings.density <= 0.0 or (borders.is_empty() and rounds.is_empty()):
		return
	var meshes: Array[ArrayMesh] = _meshes_of(
			EdgeFogPlan.field(borders, floors, settings.reach() + EdgeFogPlan.STEP * 1.5, gates, rounds), settings)
	if meshes[0] == null:
		return
	var layers: int = maxi(1, settings.layers_touch if InputMode.is_touch() else settings.layers)
	var material := ShaderMaterial.new()
	material.shader = SHADER
	# Under every other see-through thing (dust, wards, names).
	material.render_priority = -1
	material.set_shader_parameter(&"void_color", void_color)
	material.set_shader_parameter(&"wisp_color", settings.wisp_color)
	material.set_shader_parameter(&"wisp_light", settings.wisp_light)
	material.set_shader_parameter(&"floor_reach", Vector2(settings.floor_solid, settings.floor_fade))
	material.set_shader_parameter(&"pit_reach", Vector2(settings.pit_solid, settings.pit_fade))
	material.set_shader_parameter(&"turn", EdgeFogPlan.TURN)
	material.set_shader_parameter(&"wisp_amount", settings.wisp_amount)
	material.set_shader_parameter(&"wisp_metres", settings.wisp_metres)
	material.set_shader_parameter(&"drift_speed", settings.drift_speed)
	material.set_shader_parameter(&"noise", _noise_texture())
	_add_layers(&"Lowest", meshes[0], 0, 1, settings, material)
	if layers > 1 and meshes[1] != null:
		_add_layers(&"Upper", meshes[1], 1, layers, settings, material).sorting_offset = UPPER_AFTER


func clear() -> void:
	for sheets: Node in get_children():
		sheets.free()


## True when the room has no fog.
func is_clear() -> bool:
	return get_child_count() == 0


## Draws [param mesh] as the layers [param from] up to [param to] (not itself) in one draw call.
func _add_layers(layers_name: StringName, mesh: ArrayMesh, from: int, to: int, settings: EdgeFogSettings,
		material: ShaderMaterial) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = to - from
	for layer: int in range(from, to):
		multi.set_instance_transform(layer - from,
				Transform3D(Basis.IDENTITY, Vector3(0.0, LIFT + layer * settings.layer_height, 0.0)))
		# Which layer, how much less it reaches, how thick it is.
		multi.set_instance_custom_data(layer - from, Color(layer, layer * settings.layer_step_back,
				settings.density * (1.0 if layer == 0 else settings.layer_density), 0.0))
	var sheets := MultiMeshInstance3D.new()
	sheets.name = layers_name
	sheets.multimesh = multi
	sheets.material_override = material
	sheets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheets)
	return sheets


## The squares of [param field] the fog can be in, their points carrying (metres to the border, metres off the floor):
## the lowest layer's mesh, then the upper ones', without the squares wholly on the floor. Null for one with no squares.
static func _meshes_of(field: EdgeFogPlan.Field, settings: EdgeFogSettings) -> Array[ArrayMesh]:
	var on_floor: float = settings.floor_solid + settings.floor_fade * (1.0 + settings.wisp_amount * 0.5)
	var anywhere: float = settings.reach()
	var points := PackedVector3Array()
	var distances := PackedVector2Array()
	var indices := PackedInt32Array()
	var beyond := PackedInt32Array()
	# Point of the field -> its place in the mesh.
	var used := PackedInt32Array()
	used.resize(field.to_border.size())
	used.fill(-1)
	var near: PackedFloat32Array = field.to_border
	var off: PackedFloat32Array = field.off_floor
	var wide: int = field.columns
	var skip: float = anywhere + EdgeFogPlan.STEP * 1.42
	for row: int in field.rows - 1:
		for a: int in range(row * wide, row * wide + wide - 1):
			# None of the four can be in reach when one is a square's diagonal past it.
			if near[a] >= skip:
				continue
			var b: int = a + 1
			var c: int = b + wide
			var d: int = a + wide
			var nearest: float = minf(minf(near[a], near[b]), minf(near[c], near[d]))
			var all_on_floor: bool = off[a] + off[b] + off[c] + off[d] <= 0.0
			if nearest >= anywhere or (nearest >= on_floor and all_on_floor):
				continue
			for at: int in [a, b, c, d]:
				if used[at] < 0:
					used[at] = points.size()
					var point: Vector2 = field.point(at % wide, at / wide)
					points.append(Vector3(point.x, 0.0, point.y))
					distances.append(Vector2(near[at], off[at]))
			var square := PackedInt32Array([used[a], used[b], used[c], used[a], used[c], used[d]])
			indices.append_array(square)
			if not all_on_floor and nearest + settings.layer_step_back < anywhere:
				beyond.append_array(square)
	return [_mesh_of(points, distances, indices), _mesh_of(points, distances, beyond)]


static func _mesh_of(points: PackedVector3Array, distances: PackedVector2Array, indices: PackedInt32Array) -> ArrayMesh:
	if indices.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = distances
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Soft noise that repeats without a seam, made once: reading it is cheaper on a phone than working it out.
static func _noise_texture() -> Texture2D:
	if _noise == null:
		var source := FastNoiseLite.new()
		source.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		source.frequency = 0.03
		source.fractal_octaves = 3
		_noise = ImageTexture.create_from_image(source.get_seamless_image(NOISE_PIXELS, NOISE_PIXELS))
	return _noise
