class_name CaveBackdrop
extends Node3D
## The cave round a dungeon room ([AbyssLook], group Cave): the room's floor is a ledge over a dark pit. Built in code
## from the floor's patches and the room seed (it is procedural content, and only to look at: no collision, never
## saved):
## - cliffs of rock under every floor patch, with rock teeth hanging under the open edges;
## - spires rising from the pit in a band round the room (tips kept below the floor on the near side, between the
##   camera and the room, so they never hide the play);
## - the cave's far walls beyond the spires (north, east and west), lost in the fog;
## - pairs of eyes in the dark that blink now and then, and glowing motes drifting over the floor.
## All the rock is merged into one mesh (one draw call) drawn by `cave_rock.gdshader`, which sinks it to the void
## colour with depth so the pit has no visible bottom.

const ROCK_SHADER: Shader = preload("res://features/dungeon/world/cave_rock.gdshader")
## Facets of a spire or a tooth: few, for a chiselled look and a light mesh.
const FACETS: int = 6

var _rock: MeshInstance3D
var _motes: CPUParticles3D
var _eyes: Array[Node3D] = []
var _eye_timers: Array[float] = []
var _blink_left: Array[float] = []
var _look: AbyssLook
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "CaveBackdrop"


## Rebuilds the cave round [param floor_rects] (x, z of the floor-level ground patches) from [param seed_value]. No
## rects, no look or a look with the cave off: an empty cave.
func build(look: AbyssLook, floor_rects: Array[Rect2], seed_value: int) -> void:
	clear()
	_look = look
	if look == null or not look.cave_enabled or floor_rects.is_empty():
		return
	_rng.seed = seed_value
	var bounds: Rect2 = floor_rects[0]
	for r: Rect2 in floor_rects:
		bounds = bounds.merge(r)
	var st := SurfaceTool.new()
	_add_cliffs(st, floor_rects)
	_add_spires(st, bounds)
	_add_far_walls(st, bounds)
	var mesh: ArrayMesh = st.commit()
	_rock = MeshInstance3D.new()
	_rock.name = "Rock"
	_rock.mesh = mesh
	_rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rock.material_override = _rock_material(look)
	add_child(_rock)
	_add_pit_glows(bounds)
	_add_eyes(bounds)
	_add_motes(bounds)


func clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_rock = null
	_motes = null
	_eyes.clear()
	_eye_timers.clear()
	_blink_left.clear()


## A dark over the rock within [param radius] metres of [param centre] (x, z), [param amount] from 0 (none) to 1 (only
## [param color]). For the boss room; a rebuilt cave has none.
func set_gloom(centre: Vector2, radius: float, amount: float, color: Color) -> void:
	if _rock == null:
		return
	var mat := _rock.material_override as ShaderMaterial
	mat.set_shader_parameter(&"gloom_centre", centre)
	mat.set_shader_parameter(&"gloom_radius", radius)
	mat.set_shader_parameter(&"gloom_amount", amount)
	mat.set_shader_parameter(&"gloom_color", color)


func get_eye_count() -> int:
	return _eyes.size()


func _process(delta: float) -> void:
	for i: int in _eyes.size():
		if _blink_left[i] > 0.0:
			_blink_left[i] -= delta
			if _blink_left[i] <= 0.0:
				_eyes[i].scale = Vector3.ONE
			continue
		_eye_timers[i] -= delta
		if _eye_timers[i] <= 0.0:
			_eyes[i].scale = Vector3(1.0, 0.08, 1.0)
			_blink_left[i] = 0.12
			_eye_timers[i] = _rng.randf_range(_look.blink_min_seconds, maxf(_look.blink_min_seconds, _look.blink_max_seconds))


#region Rock
func _add_cliffs(st: SurfaceTool, rects: Array[Rect2]) -> void:
	var depth: float = _look.cliff_depth
	for r: Rect2 in rects:
		var box := BoxMesh.new()
		box.size = Vector3(r.size.x, depth, r.size.y)
		var centre := Vector3(r.get_center().x, -depth * 0.5 - 0.02, r.get_center().y)
		st.append_from(box, 0, Transform3D(Basis(), centre))
		_add_underhang(st, r, rects)


## Rock teeth under the open edges of [param r] (edges no other floor rect continues).
func _add_underhang(st: SurfaceTool, r: Rect2, rects: Array[Rect2]) -> void:
	var edges: Array = [
		[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(0, -1)],
		[Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), Vector2(0, 1)],
		[Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y), Vector2(-1, 0)],
		[Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(1, 0)],
	]
	for edge: Array in edges:
		var a: Vector2 = edge[0]
		var b: Vector2 = edge[1]
		var out: Vector2 = edge[2]
		var count: int = int(a.distance_to(b) * _look.underhang_per_metre)
		for i: int in count:
			var at: Vector2 = a.lerp(b, _rng.randf())
			if _inside_any(at + out * 0.6, rects):
				continue
			var length: float = _rng.randf_range(1.2, 4.5)
			var radius: float = _rng.randf_range(0.25, 0.6)
			var pos := Vector3(at.x + out.x * _rng.randf_range(0.0, 0.25), -_rng.randf_range(0.3, 1.2) - length * 0.5,
					at.y + out.y * _rng.randf_range(0.0, 0.25))
			st.append_from(_cone(radius, 0.0, length), 0, _place(pos))


func _add_spires(st: SurfaceTool, bounds: Rect2) -> void:
	var outline: float = 2.0 * (bounds.size.x + bounds.size.y)
	var count: int = int(outline * _look.spires_per_metre)
	var near_rect: Rect2 = bounds.grow(_look.spire_near)
	var far_rect: Rect2 = bounds.grow(maxf(_look.spire_far, _look.spire_near + 1.0))
	var base_y: float = -_look.cliff_depth - 6.0
	for i: int in count:
		var at := Vector2.ZERO
		var found: bool = false
		for attempt: int in 12:
			at = Vector2(_rng.randf_range(far_rect.position.x, far_rect.end.x), _rng.randf_range(far_rect.position.y, far_rect.end.y))
			if not near_rect.has_point(at):
				found = true
				break
		if not found:
			continue
		var tip: float = _spire_tip(at, bounds)
		var height: float = tip - base_y
		var radius: float = height * _rng.randf_range(0.08, 0.15)
		st.append_from(_cone(radius, radius * _rng.randf_range(0.0, 0.12), height), 0,
				_place(Vector3(at.x, base_y + height * 0.5, at.y)))
		# A smaller spire or two leaning on it.
		for k: int in _rng.randi_range(0, 2):
			var off := Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)).normalized() * radius * 1.3
			var low_tip: float = tip - _rng.randf_range(1.5, 5.0)
			var h2: float = low_tip - base_y
			var r2: float = h2 * _rng.randf_range(0.07, 0.12)
			st.append_from(_cone(r2, 0.0, h2), 0, _place(Vector3(at.x + off.x, base_y + h2 * 0.5, at.y + off.y)))


## The highest a spire at [param at] may reach: below the floor on the near side (south, between the camera and the
## room), low at the sides, tallest beyond the far side.
func _spire_tip(at: Vector2, bounds: Rect2) -> float:
	if at.y > bounds.end.y:
		return -_look.spire_near_side_depth - _rng.randf_range(0.0, 4.0)
	if at.y < bounds.position.y:
		return _rng.randf_range(-4.0, _look.spire_max_height_far)
	return _rng.randf_range(-5.0, _look.spire_max_height_side)


func _add_far_walls(st: SurfaceTool, bounds: Rect2) -> void:
	var d: float = _look.far_wall_distance
	var base_y: float = -_look.cliff_depth - 12.0
	var north_z: float = bounds.position.y - d
	var west_x: float = bounds.position.x - d
	var east_x: float = bounds.end.x + d
	var south_z: float = bounds.end.y + d * 0.4
	var lines: Array = [
		[Vector2(west_x, north_z), Vector2(east_x, north_z)],
		[Vector2(west_x, north_z), Vector2(west_x, south_z)],
		[Vector2(east_x, north_z), Vector2(east_x, south_z)],
	]
	for line: Array in lines:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var length: float = a.distance_to(b)
		var steps: int = maxi(2, int(length / 5.0))
		for i: int in steps + 1:
			var at: Vector2 = a.lerp(b, float(i) / float(steps)) + Vector2(_rng.randf_range(-2.0, 2.0), _rng.randf_range(-2.0, 2.0))
			var top: float = _look.far_wall_height * _rng.randf_range(0.45, 1.0)
			var height: float = top - base_y
			var radius: float = _rng.randf_range(4.0, 7.5)
			st.append_from(_cone(radius, radius * _rng.randf_range(0.2, 0.5), height), 0,
					_place(Vector3(at.x, base_y + height * 0.5, at.y)))
	# A few teeth hanging from the unseen roof beyond the far side.
	for i: int in 6:
		var at := Vector2(_rng.randf_range(west_x * 0.6 + bounds.get_center().x * 0.4, east_x * 0.6 + bounds.get_center().x * 0.4),
				north_z + _rng.randf_range(4.0, d * 0.5))
		var tip: float = _look.far_wall_height * _rng.randf_range(0.5, 0.9)
		var length: float = 30.0
		st.append_from(_cone(_rng.randf_range(1.5, 3.0), 0.0, length), 0,
				Transform3D(Basis(Vector3.RIGHT, PI), Vector3(at.x, tip + length * 0.5, at.y)))


static func _cone(bottom_radius: float, top_radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom_radius
	mesh.top_radius = top_radius
	mesh.height = height
	mesh.radial_segments = FACETS
	mesh.rings = 1
	mesh.cap_top = top_radius > 0.0
	mesh.cap_bottom = false
	return mesh


## A transform at [param pos] with a random turn and a slight lean, so no two pieces of rock line up.
func _place(pos: Vector3) -> Transform3D:
	var basis := Basis(Vector3.UP, _rng.randf() * TAU)
	basis = Basis(Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized(), _rng.randf_range(0.0, 0.08)) * basis
	return Transform3D(basis, pos)


static func _inside_any(at: Vector2, rects: Array[Rect2]) -> bool:
	for r: Rect2 in rects:
		if r.has_point(at):
			return true
	return false


static func _rock_material(look: AbyssLook) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ROCK_SHADER
	mat.set_shader_parameter(&"rock_color", look.rock_color)
	mat.set_shader_parameter(&"deep_color", look.deep_color)
	mat.set_shader_parameter(&"rim_color", look.rim_color)
	mat.set_shader_parameter(&"rim_strength", look.rim_strength)
	mat.set_shader_parameter(&"top_height", 0.0)
	mat.set_shader_parameter(&"fade_depth", look.fade_depth)
	mat.set_shader_parameter(&"haze", look.cave_haze)
	return mat
#endregion


#region Glows, eyes and motes
func _add_pit_glows(bounds: Rect2) -> void:
	if _look.pit_glows <= 0:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = _soft_dot()
	mat.albedo_color = _look.pit_glow_color
	mat.disable_fog = true
	mat.disable_receive_shadows = true
	var area: Rect2 = bounds.grow(_look.spire_far)
	for i: int in _look.pit_glows:
		var size: float = _rng.randf_range(_look.pit_glow_size * 0.5, _look.pit_glow_size)
		var plane := PlaneMesh.new()
		plane.size = Vector2(size, size)
		var glow := MeshInstance3D.new()
		glow.name = "PitGlow%d" % i
		glow.mesh = plane
		glow.material_override = mat
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow.position = Vector3(_rng.randf_range(area.position.x, area.end.x), -_look.cliff_depth * _rng.randf_range(0.7, 1.1),
				_rng.randf_range(area.position.y, area.end.y))
		add_child(glow)


## A white dot fading to clear at its rim (motes, pit glows); made once.
static var _dot: GradientTexture2D


static func _soft_dot() -> GradientTexture2D:
	if _dot != null:
		return _dot
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.35, Color(1, 1, 1, 0.6))
	_dot = GradientTexture2D.new()
	_dot.gradient = ramp
	_dot.fill = GradientTexture2D.FILL_RADIAL
	_dot.fill_from = Vector2(0.5, 0.5)
	_dot.fill_to = Vector2(1.0, 0.5)
	_dot.width = 64
	_dot.height = 64
	return _dot

func _add_eyes(bounds: Rect2) -> void:
	if _look.eye_pairs <= 0:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = _look.eye_color
	mat.disable_fog = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.26, 0.14)
	var near_rect: Rect2 = bounds.grow(_look.spire_near + 1.0)
	var far_rect: Rect2 = bounds.grow(_look.spire_far * 0.8)
	for i: int in _look.eye_pairs:
		var at := Vector2(_rng.randf_range(far_rect.position.x, far_rect.end.x), _rng.randf_range(far_rect.position.y, bounds.end.y))
		for attempt: int in 12:
			if not near_rect.has_point(at):
				break
			at = Vector2(_rng.randf_range(far_rect.position.x, far_rect.end.x), _rng.randf_range(far_rect.position.y, bounds.end.y))
		var pair := Node3D.new()
		pair.name = "Eyes%d" % i
		pair.position = Vector3(at.x, _rng.randf_range(-3.5, 0.5), at.y)
		for side: float in [-0.17, 0.17]:
			var eye := MeshInstance3D.new()
			eye.mesh = quad
			eye.material_override = mat
			eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			eye.position = Vector3(side, 0.0, 0.0)
			pair.add_child(eye)
		add_child(pair)
		_eyes.append(pair)
		_eye_timers.append(_rng.randf_range(0.0, _look.blink_max_seconds))
		_blink_left.append(0.0)


func _add_motes(bounds: Rect2) -> void:
	var amount: int = mini(_look.max_motes, int(bounds.get_area() * _look.motes_per_square_metre))
	if amount <= 0:
		return
	_motes = CPUParticles3D.new()
	_motes.name = "Motes"
	_motes.amount = amount
	_motes.lifetime = 7.0
	_motes.preprocess = 7.0
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(bounds.size.x * 0.5, 1.6, bounds.size.y * 0.5)
	_motes.position = Vector3(bounds.get_center().x, 1.8, bounds.get_center().y)
	_motes.direction = Vector3.UP
	_motes.spread = 180.0
	_motes.initial_velocity_min = 0.05
	_motes.initial_velocity_max = 0.25
	_motes.gravity = Vector3(0.0, 0.06, 0.0)
	_motes.scale_amount_min = 0.5
	_motes.scale_amount_max = 1.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.25, Color(1, 1, 1, 1))
	ramp.add_point(0.75, Color(1, 1, 1, 1))
	_motes.color_ramp = ramp
	var initial := Gradient.new()
	initial.set_color(0, _look.mote_color_a)
	initial.set_color(1, _look.mote_color_b)
	_motes.color_initial_ramp = initial
	var quad := QuadMesh.new()
	quad.size = Vector2(0.13, 0.13)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _soft_dot()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.disable_fog = true
	quad.material = mat
	_motes.mesh = quad
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_motes)
#endregion
